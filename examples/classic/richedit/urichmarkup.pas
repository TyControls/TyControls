unit urichmarkup;

{ Shared conventions for the two file format examples. }

{$mode objfpc}{$H+}

interface

uses
  Graphics, tyControls.RichEdit.Builder;

const
  HeadingSize: array[1..6] of Integer = (28, 24, 20, 18, 16, 14);
  CodeFont = 'Consolas';
  CodeShade = TColor($F4F2F0);
  QuoteShade = TColor($FFF7EE);

function AddLocalImage(B: TTyRichBuilder; const AFileName, ATarget: string;
  AWidthPt: Double = 0; AHeightPt: Double = 0): Boolean;

implementation

uses
  Classes, SysUtils, LazFileUtils, tyControls.RichEdit;

{ Only local paths below the document directory. Check every component before
  following it, including directory links, drive names and network shares. }
function LocalImage(const AFileName, ATarget: string): string;
var
  dir, part: string;
  i: Integer;
begin
  Result := '';
  if (AFileName = '') or (ATarget = '') or (ATarget[1] in ['/', '\']) or (Pos(':', ATarget) > 0) or
     (Pos(#0, ATarget) > 0) then Exit;
  dir := ExtractFilePath(ExpandFileName(AFileName));
  for part in ATarget.Split(['/', '\']) do
  begin
    if part = '.' then Continue;
    i := Length(part);
    if (i = 0) or (part[i] in ['.', ' ']) then Exit;
    dir := IncludeTrailingPathDelimiter(dir) + part;
    if FileIsSymlink(dir) then Exit;
  end;
  if FileExists(dir) then Result := dir;
end;

function AddLocalImage(B: TTyRichBuilder; const AFileName, ATarget: string;
  AWidthPt, AHeightPt: Double): Boolean;
var
  name, ext: string;
  bytes: TBytes;
  f: TFileStream;
begin
  Result := False;
  name := LocalImage(AFileName, ATarget);
  if name = '' then Exit;
  ext := LowerCase(ExtractFileExt(name));
  try
    if (ext = '.png') or (ext = '.jpg') or (ext = '.jpeg') then
    begin
      f := TFileStream.Create(name, fmOpenRead or fmShareDenyWrite);
      try
        bytes := nil;
        SetLength(bytes, f.Size);
        if Length(bytes) = 0 then Exit;
        f.ReadBuffer(bytes[0], Length(bytes));
      finally
        f.Free;
      end;
      B.PictureBytes(bytes, AWidthPt, AHeightPt);
    end
    else
      B.Picture(name, AWidthPt, AHeightPt);
    Result := True;
  except
    on ETyRichEdit do Exit;  // missing or unreadable: retain the literal text
    on EStreamError do Exit;
  end;
end;

end.
