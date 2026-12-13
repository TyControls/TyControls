unit ufeaturesample;

{ File > Samples > Editing and borders. A new, editable document, never a file
  that the Save command could overwrite. }

{$mode objfpc}{$H+}

interface

uses
  tyControls.RichEdit;

const
  LineStyles: array[0..3] of TTyRichBorderStyle =
    (rbsSingle, rbsDouble, rbsDashed, rbsDotted);

procedure ShowFeatureSample(Rich: TTyRichEdit);

implementation

uses
  Graphics, tyControls.RichEdit.Builder, tyControls.RichEdit.Model, utableform;

resourcestring
  rsTitle = 'Editing and borders';
  rsIntro = 'Select text to try the Format menu. Change typing preferences in Settings.';
  rsCharacters = 'Character formatting';
  rsProtected = 'Protected text';
  rsProtectedTip = 'Try editing the highlighted words. Select them and click the lock to unlock them.';
  rsHigher = 'Raised';
  rsNormal = 'Baseline';
  rsLower = 'Lowered';
  rsPositionTip = 'Change the position by 3 pt without changing the font size.';
  rsHidden = 'This note was hidden.';
  rsHiddenTip = 'Select both brackets and click the eye button to reveal a note.';
  rsTyping = 'Typing and spelling';
  rsSpellingTip = 'Turn on sample spelling marks under File > Samples. Then correct the three words.';
  rsLinkTip = 'Put the caret after the address and type a space to make a link.';
  rsBorders = 'Table borders';
  rsBorderTip = 'Select cells, choose a line style and pen color on the toolbar, then choose which borders to draw.';

procedure ShowFeatureSample(Rich: TTyRichEdit);
const
  Margin = 18;   // points
  Accent = TColor($A25916);
  Rule = TColor($AD7130);
var
  b: TTyRichBuilder;
  i: Integer;

  procedure Heading(const AText: string);
  begin
    b.Paragraph.Reset.Indent(Margin, 0, Margin).Spacing(9, 4).Font('', 13).Bold.Color(Accent).Text(AText).Reset;
  end;

  procedure Example(const AText, AHint: string);
  begin
    b.Paragraph.Reset.Indent(Margin, 0, Margin).SpaceAfter(4).Font('', 11).Text(AText)
      .Reset.Font('', 10).Text('     ' + AHint);
  end;

  function SelectText(const AText: string): Boolean;
  begin
    Rich.SelLength := 0;
    Rich.SelStart := 0;
    Result := Rich.FindNext(AText, []);
  end;

begin
  b := TTyRichBuilder.Create;
  try
    b.Indent(Margin, 0, Margin).SpaceBefore(10).Font('', 19).Bold.Text(rsTitle).Reset;
    b.Paragraph.Indent(Margin, 0, Margin).SpaceBefore(3).Font('', 10).Text(rsIntro);
    Heading(rsCharacters);
    b.Paragraph.Indent(Margin, 0, Margin).SpaceAfter(4).Font('', 11)
      .Highlight(TColor($BDF2FF)).Text(rsProtected).Reset.Font('', 10).Text('     ' + rsProtectedTip);
    Example(rsHigher + '   ' + rsNormal + '   ' + rsLower, rsPositionTip);
    Example('[ ' + rsHidden + ' ]', rsHiddenTip);
    Heading(rsTyping);
    Example('teh   recieve   adress', rsSpellingTip);
    b.Paragraph.Indent(Margin, 0, Margin).SpaceAfter(4).Font('', 10).Text(rsLinkTip)
      .Font('', 11).Text('    https://example.org');
    Heading(rsBorders);
    b.Paragraph.Indent(Margin, 0, Margin).SpaceAfter(7).Font('', 10).Text(rsBorderTip);
    b.Table([2520, 2520, 2520, 2520]).TableAlign(rraLeft, Margin * 20);
    for i := Low(LineStyles) to High(LineStyles) do
      b.Cell.CellPadding(100, 140, 100, 140)
        .CellBorders([rcsTop, rcsBottom], LineStyles[i], 30, Rule)
        .CellBorders([rcsLeft, rcsRight], rbsSingle, 10, Rule)
        .Align(paraCenter).Font('', 11).Text(BorderStyleName(LineStyles[i])).Reset;
    b.EndTable.Paragraph;
    Rich.SetContent(b);
    Rich.PlainText := False;
  finally
    b.Free;
  end;
  if SelectText(rsHigher) then Rich.SelAttributes.Offset := 60;
  if SelectText(rsLower) then Rich.SelAttributes.Offset := -60;
  if SelectText(rsHidden) then Rich.SelAttributes.Hidden := True;
  if SelectText(rsProtected) then Rich.SelAttributes.&Protected := True;
  Rich.SelLength := 0;
  Rich.SelStart := 0;
  Rich.ClearUndo;
  Rich.Modified := False;
end;

end.
