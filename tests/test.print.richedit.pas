unit test.print.richedit;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpcunit, testregistry, BGRABitmap, BGRABitmapTypes,
  tyControls.Controller, tyControls.RichEdit;

type
  TTyRichPrintTest = class(TTestCase)
  private
    C: TTyStyleController;
    R: TTyRichEdit;
    Count, InkPages, FirstInkY: Integer;
    Stop: Boolean;
    procedure Load(const ARtf: RawByteString);
    procedure Page(ANumber: Integer; APage: TBGRABitmap);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure WholeDocumentAcrossPages;
    procedure TableInkAndNoHiddenGlyphs;
    procedure PageBreakPreservesParagraphSpacing;
    procedure TrailingSpaceNeedsNoExtraPage;
    procedure FailedPageUnlocksDocument;
  end;

implementation

uses tyControls.Print.RichEdit;

procedure TTyRichPrintTest.SetUp;
begin
  C := TTyStyleController.Create(nil);
  R := TTyRichEdit.Create(nil);
  R.Controller := C;
  R.SetBounds(0, 0, 180, 80);
  Count := 0;
  InkPages := 0;
  Stop := False;
end;

procedure TTyRichPrintTest.TearDown;
begin
  R.Free;
  C.Free;
end;

procedure TTyRichPrintTest.Page(ANumber: Integer; APage: TBGRABitmap);
var
  x, y: Integer;
begin
  Inc(Count);
  AssertEquals(Count, ANumber);
  AssertTrue('read lock', R.Document.Saving);
  if Stop then raise EAbort.Create('stop');
  for y := 0 to APage.Height - 1 do
    for x := 0 to APage.Width - 1 do
      if APage.GetPixel(x, y) <> BGRAWhite then
      begin
        FirstInkY := y;
        Inc(InkPages);
        Exit;
      end;
end;

procedure TTyRichPrintTest.WholeDocumentAcrossPages;
var
  s: TStringList;
  i: Integer;
begin
  s := TStringList.Create;
  try
    for i := 1 to 30 do s.Add('line ' + IntToStr(i));
    R.Lines := s;
  finally
    s.Free;
  end;
  R.SelStart := 2;
  R.SelLength := 2;
  R.Zoom := 200;
  TyRichRenderPages(R, 320, 150, 96, @Page);
  AssertTrue('the last page beyond the view', Count > 1);
  AssertEquals('no blank page', Count, InkPages);
  AssertEquals('ne', R.SelText);
  AssertEquals(200, R.Zoom);
end;

procedure TTyRichPrintTest.Load(const ARtf: RawByteString);
var
  st: TStringStream;
begin
  st := TStringStream.Create(ARtf);
  try
    R.LoadFromStream(st, rfRtf);
    R.FinishLoading;
  finally
    st.Free;
  end;
end;

procedure TTyRichPrintTest.TableInkAndNoHiddenGlyphs;
begin
  Load('{\rtf1\v only hidden}');
  TyRichRenderPages(R, 320, 300, 96, @Page);
  AssertEquals('no ink', 0, InkPages);
  AssertEquals(1, Count);
  R.Lines.Clear;
  AssertTrue(R.InsertTable(2, 2));
  Count := 0;
  TyRichRenderPages(R, 640, 300, 96, @Page);
  AssertEquals('table borders', 1, InkPages);
end;

procedure TTyRichPrintTest.PageBreakPreservesParagraphSpacing;
var
  expectedY: Integer;
begin
  { At 96 dpi each line takes 32 pixels. There are only 18 pixels left
    for the second paragraph, which needs a 16-pixel gap and a full line. }
  Load('{\rtf1\fs20\sl-480\slmult0\sb240 second}');
  TyRichRenderPages(R, 320, 50, 96, @Page);
  AssertEquals(1, InkPages);
  expectedY := FirstInkY;
  Count := 0;
  InkPages := 0;
  Load('{\rtf1\fs20\sl-480\slmult0 first\par\sb240 second}');
  TyRichRenderPages(R, 320, 50, 96, @Page);
  AssertEquals(2, Count);
  AssertEquals(2, InkPages);
  AssertEquals('space before the second paragraph', expectedY, FirstInkY);
end;

procedure TTyRichPrintTest.TrailingSpaceNeedsNoExtraPage;
begin
  Load('{\rtf1\fs20\sl-480\slmult0\sa480 last}');
  TyRichRenderPages(R, 320, 50, 96, @Page);
  AssertEquals(1, Count);
  AssertEquals(1, InkPages);
end;

procedure TTyRichPrintTest.FailedPageUnlocksDocument;
begin
  R.Lines.Text := 'abc';
  Stop := True;
  try
    TyRichRenderPages(R, 200, 100, 96, @Page);
    Fail('a page must have been offered');
  except
    on EAbort do ;
  end;
  AssertFalse(R.Document.Saving);
  R.SelectAll;
  R.SelText := 'ok';
  AssertEquals('ok', R.Lines[0]);
end;

initialization
  RegisterTest(TTyRichPrintTest);
end.
