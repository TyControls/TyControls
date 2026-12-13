unit energy_visuals;

{$mode objfpc}{$H+}{$modeswitch advancedrecords}

interface

uses
  Classes, Types, Controls, tyControls.Image, tyControls.Shape, tyControls.Painter;

type
  { Keep the designer bounds as the source of the landscape layout. Each
    resize starts from these values so rounding never accumulates. }
  TTileLayout = record
    Panel: TWinControl;
    Landscape, Portrait: TRect;
    Size: TSize;
    Children: array of record
      Control: TControl;
      Bounds: TRect;
      FontHeight: Integer;
    end;
    procedure Capture(APanel: TWinControl; X, Y, W, H: Integer);
    procedure Arrange(ASurface: TWinControl; const ADesign: TSize);
  end;

procedure LoadArtwork(const Images: array of TTyImage);
procedure DrawFloor(P: TTyPainter; const Bounds: TRect; AUnderline: TTyShape);
procedure DrawGlow(P: TTyPainter; ALink, AElbow, ATail: TTyShape; const Token: string);
procedure MovePulses(ALink, AFirst, ASecond: TTyShape; Phase: Double);

implementation

uses
  SysUtils, Math, LCLType, Graphics, GraphType, IntfGraphics, BGRABitmap, BGRABitmapTypes,
  tyControls.Controller, tyControls.Types, tyControls.GlyphButtons,
  tyControls.TyLabel, tyControls.Chart, tyControls.Segmented;

procedure TTileLayout.Capture(APanel: TWinControl; X, Y, W, H: Integer);
var
  I: Integer;
  C: TControl;
begin
  Panel := APanel;
  Landscape := Panel.BoundsRect;
  Portrait := Rect(X, Y, X + W, Y + H);
  Size := Panel.ClientRect.Size;
  SetLength(Children, Panel.ControlCount);
  for I := 0 to High(Children) do
  begin
    C := Panel.Controls[I];
    Children[I].Control := C;
    Children[I].Bounds := C.BoundsRect;
    if (C is TTyLabel) or (C is TTyChart) or (C is TTySegmented) then
      Children[I].FontHeight := C.Font.Height;
  end;
end;

procedure FitLabel(L: TTyLabel);
var
  W, H: Integer;
begin
  L.MeasureCaption(L.Font.PixelsPerInch, 0, W, H);
  while (W > L.Width) and (L.Font.Size > 1) do
  begin
    L.Font.Size := Max(1, Trunc(L.Font.Size * L.Width / W));
    L.MeasureCaption(L.Font.PixelsPerInch, 0, W, H);
  end;
end;

procedure TTileLayout.Arrange(ASurface: TWinControl; const ADesign: TSize);
var
  SX, SY, Factor: Double;
  I: Integer;
  C: TControl;

  procedure Place(AControl: TControl; const R: TRect);
  var
    X, Y: Integer;
  begin
    X := Round(R.Left * SX);
    Y := Round(R.Top * SY);
    AControl.SetBounds(X, Y, Max(1, Round(R.Right * SX) - X),
      Max(1, Round(R.Bottom * SY) - Y));
  end;

begin
  if ASurface.ClientWidth < ASurface.ClientHeight then
  begin
    SX := ASurface.ClientWidth / 1080;
    SY := ASurface.ClientHeight / 1920;
    Place(Panel, Portrait);
  end
  else
  begin
    SX := ASurface.ClientWidth / Max(1, ADesign.cx);
    SY := ASurface.ClientHeight / Max(1, ADesign.cy);
    Place(Panel, Landscape);
  end;
  SX := Panel.ClientWidth / Max(1, Size.cx);
  SY := Panel.ClientHeight / Max(1, Size.cy);
  Factor := Min(SX, SY * 1.12);
  for I := 0 to High(Children) do
  begin
    C := Children[I].Control;
    if Children[I].FontHeight <> 0 then
      C.Font.Height := Round(Children[I].FontHeight * Factor);
    Place(C, Children[I].Bounds);
    if C is TTyLabel then FitLabel(TTyLabel(C));
    if C is TTyGlyphButton then
      TTyGlyphButton(C).GlyphSize := Max(10, Round(0.56 * Min(C.Width, C.Height) *
        96 / Max(1, C.Font.PixelsPerInch)));
  end;
end;

procedure LoadArtwork(const Images: array of TTyImage);
const
  Parts: array[0..3] of TRect = (
    (Left: 90; Top: 38; Right: 404; Bottom: 360),
    (Left: 76; Top: 380; Right: 398; Bottom: 618),
    (Left: 66; Top: 645; Right: 413; Bottom: 912),
    (Left: 425; Top: 99; Right: 1656; Bottom: 896));
var
  Stream: TResourceStream;
  Atlas, Part: TBGRABitmap;
  Pixels: TLazIntfImage;
  PNG: TPortableNetworkGraphic;
  I: Integer;
begin
  // The four Picture fields contain compact 1280-wide previews. Load the
  // same artwork at source resolution for full-screen and high DPI.
  Stream := TResourceStream.Create(HInstance, 'CAMPUS', RT_RCDATA);
  try
    Atlas := TBGRABitmap.Create(Stream);
    try
      for I := 0 to High(Parts) do
      begin
        Part := Atlas.GetPart(Parts[I]) as TBGRABitmap;
        try
          // Preserve alpha across widgetsets, including Win32 where a
          // bitmap handle alone can lose the transparent background.
          Pixels := TLazIntfImage.Create(Part.Width, Part.Height, [riqfRGB, riqfAlpha]);
          try
            Pixels.CopyPixels(Part);
            PNG := TPortableNetworkGraphic.Create;
            try
              PNG.LoadFromIntfImage(Pixels);
              Images[I].Picture.Assign(PNG);
            finally
              PNG.Free;
            end;
          finally
            Pixels.Free;
          end;
        finally
          Part.Free;
        end;
      end;
    finally
      Atlas.Free;
    end;
  finally
    Stream.Free;
  end;
end;

function TokenColor(const Name: string; Alpha: Byte): TTyColor;
var
  Color: TTyColor;
begin
  Color := TyDefaultController.Model.ResolveColorToken(Name, 0);
  Result := TyRGBA(TyRedOf(Color), TyGreenOf(Color), TyBlueOf(Color), Alpha);
end;

procedure DrawFloor(P: TTyPainter; const Bounds: TRect; AUnderline: TTyShape);
var
  I: Integer;
  SX, SY, Scale, Y: Double;
begin
  SX := Bounds.Width / 976;
  SY := Bounds.Height / 500;
  Scale := Min(SX, SY) * 96 / P.PPI;
  P.BeginPath;
  for I := -14 to 14 do
  begin
    P.MoveTo((I * 76) * SX, 52 * SY);
    P.LineTo((I * 76 + 1030) * SX, 494 * SY);
    P.MoveTo((I * 76) * SX, 494 * SY);
    P.LineTo((I * 76 + 1030) * SX, 52 * SY);
  end;
  P.StrokePath(TokenColor('--rule', 70), 0.9 * Scale);

  Y := AUnderline.Top + AUnderline.Height / 2;
  P.BeginPath;
  P.MoveTo(AUnderline.Left - 12 * SX, Y - 12 * SY);
  P.LineTo(AUnderline.Left, Y);
  P.MoveTo(AUnderline.BoundsRect.Right, Y);
  P.LineTo(AUnderline.BoundsRect.Right + 12 * SX, Y - 12 * SY);
  P.StrokePath(TokenColor('--accent', 255), 2 * Scale);
end;

procedure DrawGlow(P: TTyPainter; ALink, AElbow, ATail: TTyShape; const Token: string);
var
  Y, X, Scale: Double;
begin
  // The wire itself is a set of editable shapes. Only its halo is painted.
  Y := ALink.Top + ALink.Height / 2;
  P.BeginPath;
  P.MoveTo(ALink.Left, Y);
  if AElbow <> nil then
  begin
    X := AElbow.Left + AElbow.Width / 2;
    P.LineTo(X, Y);
    Y := ATail.Top + ATail.Height / 2;
    P.LineTo(X, Y);
  end;
  P.LineTo(ATail.BoundsRect.Right, Y);
  Scale := ALink.Height * 96 / P.PPI;
  P.StrokePath(TokenColor(Token, 37), 3.75 * Scale);
  P.StrokePath(TokenColor(Token, 96), 1.75 * Scale);
end;

procedure MovePulses(ALink, AFirst, ASecond: TTyShape; Phase: Double);
var
  Span: Integer;
begin
  Span := Round(ALink.Parent.ClientWidth * 119 / 976);
  AFirst.Left := ALink.Left + Round((0.42 + Phase) * Span) - AFirst.Width div 2;
  ASecond.Left := ALink.Left + Round((0.42 + Frac(Phase + 0.5)) * Span) - ASecond.Width div 2;
end;

end.
