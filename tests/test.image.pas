unit test.image;
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, fpcunit, testregistry, Forms, Controls, Graphics,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Base, tyControls.Painter, tyControls.Image, tyControls.ImageCollection;
type
  TTyImageAccess = class(TTyImage)
  public
    procedure RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
  end;

  TImageTest = class(TTestCase)
  published
    procedure TestTypeKey;
    procedure TestPropertyDefaults;
    procedure TestPropertyRoundTrip;
    // TyImageFitRect: concrete numbers for every mode combination.
    procedure TestFitNoneCentered;
    procedure TestFitNoneTopLeft;
    procedure TestFitStretch;
    procedure TestFitProportionalCentered;
    procedure TestFitProportionalTopLeft;
    procedure TestFitProportionalWideSource;
    procedure TestFitDegenerate;
    procedure TestFitStretchIgnoredWhenProportional;
    // Paint safety.
    procedure TestPaintEmptyPictureNoRaise;
    procedure TestPaintWithBitmapNoRaise;
    { #646. Every bitmap that was drawn on has a mask, and on GTK3 the LCL makes one that is too
      short when it copies the bitmap. }
    procedure TestADrawnPictureHasNoHoles;
    { ... and one that is Masked keeps them. }
    procedure TestAMaskedPictureKeepsItsHoles;
    procedure TestTheTransparentColourIsNotThere;
    { #648. The LCL makes a mask of the colour of the lower left pixel when it loads a BMP. Only
      Transparent uses it, and the import into a collection. }
    procedure TestALoadedBmpHasHolesOnlyWhenTransparent;
    procedure TestALoadedBmpIsImportedWithoutItsGround;
    { The alpha of a PNG, the picture's own and with a mask asked for besides. }
    procedure TestAPictureKeepsItsAlpha;
  end;
implementation

procedure TTyImageAccess.RenderTo(ACanvas: TCanvas; const ARect: TRect; APPI: Integer);
begin
  inherited RenderTo(ACanvas, ARect, APPI);
end;

procedure TImageTest.TestTypeKey;
var
  I: TTyImage;
begin
  I := TTyImage.Create(nil);
  try
    // Reuses the panel surface token — no new .tycss rule.
    AssertEquals('TyImage', (I as ITyStyleable).GetStyleTypeKey);
  finally
    I.Free;
  end;
end;

procedure TImageTest.TestPropertyDefaults;
var
  I: TTyImage;
begin
  I := TTyImage.Create(nil);
  try
    AssertFalse('Stretch default False', I.Stretch);
    AssertFalse('Proportional default False', I.Proportional);
    // Both of these were True and are now False: they carry LCL's NAME, so they have to
    // carry LCL's default too or a .lfm converted from TImage silently re-lays-out.
    // See test.parity.image.pas TTyImageDefaultsTest for the whole argument.
    AssertFalse('Center default False, as on TImage', I.Center);
    AssertFalse('Transparent default False, as on TImage', I.Transparent);
    AssertTrue('Picture is created (non-nil)', I.Picture <> nil);
  finally
    I.Free;
  end;
end;

procedure TImageTest.TestPropertyRoundTrip;
var
  I: TTyImage;
begin
  I := TTyImage.Create(nil);
  try
    I.Stretch := True;      AssertTrue('Stretch round-trips', I.Stretch);
    I.Proportional := True; AssertTrue('Proportional round-trips', I.Proportional);
    I.Center := False;      AssertFalse('Center round-trips', I.Center);
    I.Transparent := False; AssertFalse('Transparent round-trips', I.Transparent);
  finally
    I.Free;
  end;
end;

{ --- TyImageFitRect: exact rects for each mode combination --- }

procedure TImageTest.TestFitNoneCentered;
var
  R: TRect;
begin
  // src 100x50 into 200x200, no scale, centered -> Rect(50,75,150,125).
  R := TyImageFitRect(100, 50, 200, 200, False, False, True);
  AssertEquals('none+center left', 50, R.Left);
  AssertEquals('none+center top', 75, R.Top);
  AssertEquals('none+center right', 150, R.Right);
  AssertEquals('none+center bottom', 125, R.Bottom);
end;

procedure TImageTest.TestFitNoneTopLeft;
var
  R: TRect;
begin
  // src 100x50 into 200x200, no scale, top-left -> Rect(0,0,100,50).
  R := TyImageFitRect(100, 50, 200, 200, False, False, False);
  AssertEquals('none+topleft left', 0, R.Left);
  AssertEquals('none+topleft top', 0, R.Top);
  AssertEquals('none+topleft right', 100, R.Right);
  AssertEquals('none+topleft bottom', 50, R.Bottom);
end;

procedure TImageTest.TestFitStretch;
var
  R: TRect;
begin
  // Stretch fills the dest exactly, regardless of Center -> Rect(0,0,200,200).
  R := TyImageFitRect(100, 50, 200, 200, True, False, True);
  AssertEquals('stretch left', 0, R.Left);
  AssertEquals('stretch top', 0, R.Top);
  AssertEquals('stretch right', 200, R.Right);
  AssertEquals('stretch bottom', 200, R.Bottom);
end;

procedure TImageTest.TestFitProportionalCentered;
var
  R: TRect;
begin
  // Proportional ALONE only shrinks (LCL's rule): a 400x200 source into 200x200 scales
  // by 0.5 -> 200x100, centered -> Rect(0,50,200,150).
  R := TyImageFitRect(400, 200, 200, 200, False, True, True);
  AssertEquals('prop+center left', 0, R.Left);
  AssertEquals('prop+center top', 50, R.Top);
  AssertEquals('prop+center right', 200, R.Right);
  AssertEquals('prop+center bottom', 150, R.Bottom);

  // ...and a source SMALLER than the control keeps its natural size. It used to be blown
  // up, so a 16x16 icon on a 200x200 image looked like a broken icon rather than a
  // property doing what it said.
  R := TyImageFitRect(16, 16, 200, 200, False, True, True);
  AssertEquals('small source keeps its width', 16, R.Right - R.Left);
  AssertEquals('small source keeps its height', 16, R.Bottom - R.Top);
  AssertEquals('and is centered', 92, R.Left);

  // Enlargement is opt-in: Proportional + Stretch scales up, aspect preserved.
  R := TyImageFitRect(16, 16, 200, 200, True, True, True);
  AssertEquals('prop+stretch enlarges', 200, R.Right - R.Left);
end;

procedure TImageTest.TestFitProportionalTopLeft;
var
  R: TRect;
begin
  // Same shrink fit as above but top-left -> Rect(0,0,200,100).
  R := TyImageFitRect(400, 200, 200, 200, False, True, False);
  AssertEquals('prop+topleft left', 0, R.Left);
  AssertEquals('prop+topleft top', 0, R.Top);
  AssertEquals('prop+topleft right', 200, R.Right);
  AssertEquals('prop+topleft bottom', 100, R.Bottom);
end;

procedure TImageTest.TestFitProportionalWideSource;
var
  R: TRect;
begin
  // src 200x400 (portrait) into 200x200: limiting axis is height, scale 0.5 -> 100x200,
  // centered horizontally -> Rect(50,0,150,200).
  R := TyImageFitRect(200, 400, 200, 200, False, True, True);
  AssertEquals('prop portrait left', 50, R.Left);
  AssertEquals('prop portrait top', 0, R.Top);
  AssertEquals('prop portrait right', 150, R.Right);
  AssertEquals('prop portrait bottom', 200, R.Bottom);
end;

procedure TImageTest.TestFitDegenerate;
var
  R: TRect;
begin
  // Zero/negative sizes -> empty rect at origin (never raises, never negative extents).
  R := TyImageFitRect(0, 50, 200, 200, True, True, True);
  AssertEquals('degenerate empty width', 0, R.Right - R.Left);
  AssertEquals('degenerate empty height', 0, R.Bottom - R.Top);
  R := TyImageFitRect(100, 50, 0, 0, False, True, True);
  AssertEquals('degenerate dest empty width', 0, R.Right - R.Left);
  AssertEquals('degenerate dest empty height', 0, R.Bottom - R.Top);
end;

procedure TImageTest.TestFitStretchIgnoredWhenProportional;
var
  R: TRect;
begin
  // When Proportional is set, Stretch is ignored: the fit is the letterbox rect,
  // NOT the full-dest stretch. src 100x50 into 200x200 -> Rect(0,50,200,150).
  R := TyImageFitRect(100, 50, 200, 200, True, True, True);
  AssertEquals('prop wins left', 0, R.Left);
  AssertEquals('prop wins top', 50, R.Top);
  AssertEquals('prop wins right', 200, R.Right);
  AssertEquals('prop wins bottom', 150, R.Bottom);
end;

{ --- Paint safety --- }

procedure TImageTest.TestPaintEmptyPictureNoRaise;
var
  F: TCustomForm;
  I: TTyImageAccess;
  Bmp: TBitmap;
begin
  F := TCustomForm.CreateNew(nil);
  Bmp := TBitmap.Create;
  try
    I := TTyImageAccess.Create(F);
    I.Parent := F;
    Bmp.PixelFormat := pf32bit;
    Bmp.SetSize(120, 90);
    // Empty picture: Paint must draw nothing and never dereference a nil graphic.
    I.RenderTo(Bmp.Canvas, Rect(0, 0, 120, 90), 96);
    AssertTrue('empty-picture RenderTo executed without exception', True);
  finally
    Bmp.Free;
    F.Free;
  end;
end;

{ Small opaque red bitmap centered into a white backdrop: the render must not raise,
  and the centre pixel must carry the image (red), proving the composite path ran. }
procedure TImageTest.TestPaintWithBitmapNoRaise;
var
  G: TTyImageAccess;
  Src: TBitmap;
  Dst: TBitmap;
  Reread: TBGRABitmap;
  px: TBGRAPixel;
begin
  G := TTyImageAccess.Create(nil);
  Src := TBitmap.Create;
  Dst := TBitmap.Create;
  try
    G.Font.PixelsPerInch := 96;
    // A 40x40 solid red source assigned to the Picture. pf24bit (no alpha channel)
    // so BGRA loads it fully opaque — a pf32bit LCL bitmap can carry zeroed alpha,
    // which dmDrawWithTransparency would then draw as invisible.
    Src.PixelFormat := pf24bit;
    Src.SetSize(40, 40);
    Src.Canvas.Brush.Color := clRed;
    Src.Canvas.FillRect(0, 0, 40, 40);
    G.Picture.Assign(Src);
    G.Center := True;   // native size, centered in the 120x120 client
    // Explicit now that Transparent defaults to False: this test reads the backdrop
    // through the control, so the panel surface must not be painted over it.
    G.Transparent := True;

    Dst.PixelFormat := pf32bit;
    Dst.SetSize(120, 120);
    Dst.Canvas.Brush.Color := clWhite;
    Dst.Canvas.FillRect(0, 0, 120, 120);
    G.RenderTo(Dst.Canvas, Rect(0, 0, 120, 120), 96);

    Reread := TBGRABitmap.Create(Dst);
    try
      // Centre pixel sits inside the centered 40x40 red block -> red-dominant.
      px := Reread.GetPixel(60, 60);
      AssertTrue('centre pixel carries the image (red-dominant)',
        (px.red > 150) and (px.green < 100) and (px.blue < 100));
      // A far corner is outside the image -> the white backdrop shows through
      // (Transparent=True: no panel fill painted).
      px := Reread.GetPixel(4, 4);
      AssertTrue('corner shows the transparent backdrop (white)',
        (px.red > 200) and (px.green > 200) and (px.blue > 200));
    finally
      Reread.Free;
    end;
  finally
    Dst.Free;
    Src.Free;
    G.Free;
  end;
end;

const
  PicW = 120;
  PicH = 80;

{ Drawn on its canvas, blue above and red below. }
function TwoColours: TBitmap;
begin
  Result := TBitmap.Create;
  Result.SetSize(PicW, PicH);
  Result.Canvas.Brush.Color := clBlue;
  Result.Canvas.FillRect(0, 0, PicW, PicH div 2);
  Result.Canvas.Brush.Color := clRed;
  Result.Canvas.FillRect(0, PicH div 2, PicW, PicH);
end;

{ The pixels of ABmp that are not there, in its upper and its lower half. }
procedure CountHoles(ABmp: TBGRABitmap; out AAbove, ABelow: Integer);
var
  x, y: Integer;
begin
  AAbove := 0;
  ABelow := 0;
  for y := 0 to PicH - 1 do
    for x := 0 to PicW - 1 do
      if ABmp.GetPixel(x, y).alpha = 0 then
        if y < PicH div 2 then Inc(AAbove) else Inc(ABelow);
end;

procedure TImageTest.TestADrawnPictureHasNoHoles;
type
  TMaskKind = (mkNoneAskedFor, mkLeftOver, mkEmpty);
var
  img: TTyImageAccess;
  coll: TTyImageCollection;
  pic, screen: TBitmap;
  got: TBGRABitmap;
  mask: TMaskKind;
  above, below, x, y: Integer;
  what: string;
begin
  for mask in TMaskKind do
  begin
    WriteStr(what, mask);
    img := TTyImageAccess.Create(nil);
    coll := TTyImageCollection.Create(nil);
    screen := TBitmap.Create;
    pic := TwoColours;
    try
      if mask = mkLeftOver then
      begin
        pic.Mask(clRed);
        pic.Masked := False;
      end;
      img.Picture.Bitmap.Assign(pic);
      img.Transparent := mask = mkEmpty;
      AssertEquals(what + ', setup: masked', mask = mkEmpty, img.Picture.Bitmap.Masked);

      got := TyBitmapOfGraphic(img.Picture.Graphic);
      try
        CountHoles(got, above, below);
        AssertEquals(what + ', holes in the bitmap', 0, above + below);
      finally
        got.Free;
      end;

      coll.AddPicture('p', img.Picture);
      got := coll.GetBitmap('p', PicW);
      try
        AssertTrue(what + ', in a collection', got <> nil);
        above := 0;
        for y := 0 to got.Height - 1 do
          for x := 0 to got.Width - 1 do
            if got.GetPixel(x, y).alpha > 0 then Inc(above);
        AssertEquals(what + ', pixels of the picture in a collection', PicW * PicH, above);
      finally
        got.Free;
      end;

      screen.SetSize(PicW, PicH);
      screen.Canvas.Brush.Color := clLime;
      screen.Canvas.FillRect(0, 0, PicW, PicH);
      img.RenderTo(screen.Canvas, Rect(0, 0, PicW, PicH), 96);
      AssertEquals(what + ', the picture is drawn', Integer(clRed),
        Integer(screen.Canvas.Pixels[PicW div 2, PicH * 3 div 4]));
      AssertEquals(what + ', all of it', Integer(clRed),
        Integer(screen.Canvas.Pixels[PicW - 9, PicH - 5]));
    finally
      pic.Free;
      screen.Free;
      coll.Free;
      img.Free;
    end;
  end;
end;

procedure TImageTest.TestAMaskedPictureKeepsItsHoles;
var
  pic: TBitmap;
  got: TBGRABitmap;
  above, below: Integer;
begin
  pic := TwoColours;
  try
    pic.Mask(clRed);
    AssertTrue('setup: masked', pic.Masked);
    got := TyBitmapOfGraphic(pic);
    try
      CountHoles(got, above, below);
      AssertEquals('what is masked is not there', PicW * PicH div 2, below);
      AssertEquals('the rest is', 0, above);
    finally
      got.Free;
    end;
  finally
    pic.Free;
  end;
end;

procedure TImageTest.TestTheTransparentColourIsNotThere;
var
  pic: TBitmap;
  got: TBGRABitmap;
  above, below: Integer;
begin
  pic := TwoColours;
  try
    pic.TransparentColor := clBlue;   // not the colour of the lower left corner
    pic.TransparentMode := tmFixed;
    pic.Transparent := True;
    got := TyBitmapOfGraphic(pic);
    try
      CountHoles(got, above, below);
      AssertEquals('the transparent colour is not there', PicW * PicH div 2, above);
      AssertEquals('the rest is', 0, below);
    finally
      got.Free;
    end;
  finally
    pic.Free;
  end;
end;

{ A BMP file of the picture, loaded into APicture. }
procedure LoadBmp(APicture: TPicture);
var
  pic: TBitmap;
  s: TMemoryStream;
begin
  s := TMemoryStream.Create;
  pic := TwoColours;
  try
    pic.SaveToStream(s);
    s.Position := 0;
    APicture.Bitmap.LoadFromStream(s);
  finally
    pic.Free;
    s.Free;
  end;
end;

procedure TImageTest.TestALoadedBmpHasHolesOnlyWhenTransparent;
var
  img: TTyImageAccess;
  screen: TBitmap;
  seeThrough: Boolean;
  above, below: TColor;
  what: string;
begin
  for seeThrough := False to True do
  begin
    WriteStr(what, 'Transparent ', seeThrough);
    img := TTyImageAccess.Create(nil);
    screen := TBitmap.Create;
    try
      LoadBmp(img.Picture);
      img.Transparent := seeThrough;
      screen.SetSize(PicW, PicH);
      screen.Canvas.Brush.Color := clLime;
      screen.Canvas.FillRect(0, 0, PicW, PicH);
      img.RenderTo(screen.Canvas, Rect(0, 0, PicW, PicH), 96);
      above := screen.Canvas.Pixels[PicW div 2, PicH div 4];
      below := screen.Canvas.Pixels[PicW div 2, PicH * 3 div 4];
      AssertEquals(what + ', the rest', Integer(clBlue), Integer(above));
      if seeThrough then
        AssertEquals(what + ', the colour of the lower left pixel', Integer(clLime), Integer(below))
      else
        AssertEquals(what + ', the colour of the lower left pixel', Integer(clRed), Integer(below));
    finally
      screen.Free;
      img.Free;
    end;
  end;
end;

procedure TImageTest.TestALoadedBmpIsImportedWithoutItsGround;
var
  coll: TTyImageCollection;
  pic: TPicture;
  got: TBGRABitmap;
begin
  coll := TTyImageCollection.Create(nil);
  pic := TPicture.Create;
  got := nil;
  try
    LoadBmp(pic);
    coll.AddPicture('p', pic);
    got := coll.GetBitmap('p', PicW);   // a square, the picture in the middle
    AssertEquals('the rest', 255, got.GetPixel(PicW div 2, PicW div 2 - PicH div 4).alpha);
    AssertEquals('the colour of the lower left pixel', 0,
      got.GetPixel(PicW div 2, PicW div 2 + PicH div 4).alpha);
  finally
    got.Free;
    pic.Free;
    coll.Free;
  end;
end;

procedure TImageTest.TestAPictureKeepsItsAlpha;
var
  png: TPortableNetworkGraphic;
  src, got: TBGRABitmap;
  s: TMemoryStream;
  ask: Boolean;
  above, below: Integer;
  what: string;
begin
  for ask := False to True do
  begin
    WriteStr(what, 'Transparent ', ask);
    s := TMemoryStream.Create;
    src := TBGRABitmap.Create(PicW, PicH);
    png := TPortableNetworkGraphic.Create;
    try
      src.FillRect(0, PicH div 2, PicW, PicH, BGRA(200, 40, 40, 128), dmSet);
      src.SaveToStreamAsPng(s);
      s.Position := 0;
      png.LoadFromStream(s);
      png.Transparent := ask;
      got := TyBitmapOfGraphic(png);
      try
        CountHoles(got, above, below);
        AssertEquals(what + ', what is clear', PicW * PicH div 2, above);
        AssertEquals(what + ', what is not', 0, below);
        AssertEquals(what + ', half there', 128, got.GetPixel(PicW div 2, PicH - 4).alpha);
      finally
        got.Free;
      end;
    finally
      png.Free;
      src.Free;
      s.Free;
    end;
  end;
end;

initialization
  RegisterTest(TImageTest);
end.
