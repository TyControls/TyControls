unit test.ribbon;
{$mode objfpc}{$H+}
interface
uses
  Classes, SysUtils, Types, Controls, Forms, LCLType, LCLIntf, LMessages, fpcunit, testregistry,
  tyControls.Base, tyControls.Ribbon, tyControls.PopupSurface, tyControls.Button,
  Menus, tyControls.Menu, tyControls.RibbonGallery, tyControls.RibbonAppMenu, tyControls.RibbonBackstage,
  test.monitorscale,   // #667
  test.adoptwatch;   // #382: the form that counts its layout passes, and LookAt

type
  { Cracker for the protected designer-path members (SetDesigning). }
  TRibbonDesignAccess = class(TTyRibbon);

  TRibbonTest = class(TTestCase)
  private
    FChanged: Integer;
    procedure HandleChange(Sender: TObject);
  published
    procedure GroupContentRectSubtractsBand;
    procedure DesignHitTestPassesPageTabsNotFileChrome;
    procedure GroupContentRectClampsBand;
    procedure TypeKeys;
    procedure AddPageGrowsCountAndActivates;
    procedure TabCaptionFollowsPages;
    procedure RemovePageReindexesActive;
    procedure RemoveActivePageFiresOnChange;
    procedure ContextPageHiddenUntilContextShown;
    procedure HidingActiveContextReanchorsAndFires;
    procedure SettingContextHidesTabWhenInactive;
    procedure OverflowCountCollapsesTrailingGroups;
    procedure VisibleGroupCountFits;
    procedure CollapseRectAtRightEnd;
    procedure MinimizedCollapsesAndRestoresHeight;
    procedure FileTabRoundTripAndDefaults;
    procedure DefaultAligns;
    procedure APageThatLeavesIsForgotten;
    procedure AMinimisedRibbonReadBackExpandsToABand;
    { The page keeps its groups in step after the first layout (#136): a freed group leaves the
      layout, one added later goes last, and one the application hid stays hidden. }
    procedure APageForgetsAFreedGroup;
    procedure AGroupAddedLaterGoesLast;
    procedure AHiddenGroupStaysHidden;
    procedure AnOverflowedGroupComesBackWithRoom;
    procedure AGroupHiddenWhileOverflowedStaysHidden;
    { #777 }
    procedure TheDesignerLeavesVisibleAlone;
    procedure GroupsPastTheEndKeepTheirOrder;
    procedure AGroupMovedAwayIsForgotten;
    { Freed while the overflow fly-out holds it, where the page is not its parent. }
    procedure AGroupFreedInTheFlyOutIsForgotten;
    { #382: the More fly-out takes the groups that do not fit, and gives them back. }
    procedure MoreTakesTheGroupsOutInOnePagePass;
    procedure TheGroupsGoBackHiddenInOnePagePass;
  end;

implementation

type
  TRibbonPageAccess = class(TTyRibbonPage)
  public
    procedure Lay;
  end;

procedure TRibbonPageAccess.Lay;
var
  r: TRect;
begin
  r := Rect(0, 0, Width, Height);
  AlignControls(nil, r);
end;

type
  TRibbonGroupClass = class of TTyRibbonGroup;

  { #382: a group that watches itself the way test.adoptwatch's TWatchedContent does: after
    every change to its parent, visibility or bounds, is it showing on Home, and where. }
  TWatchedGroup = class(TTyRibbonGroup)
  protected
    procedure SetParent(NewParent: TWinControl); override;
    procedure SetVisible(Value: Boolean); override;
    procedure ChangeBounds(ALeft, ATop, AWidth, AHeight: Integer;
      KeepBase: Boolean); override;
  public
    Home: TWinControl;
    HomeBounds: TRect;
    Watching: Boolean;
    ShownOnHome: Integer;
    ShownMisplaced: Integer;
    procedure Look;
  end;

procedure TWatchedGroup.Look;
begin
  if Watching then LookAt(Self, Home, HomeBounds, ShownOnHome, ShownMisplaced);
end;

procedure TWatchedGroup.SetParent(NewParent: TWinControl);
begin
  inherited SetParent(NewParent);
  Look;
end;

procedure TWatchedGroup.SetVisible(Value: Boolean);
begin
  inherited SetVisible(Value);
  Look;
end;

procedure TWatchedGroup.ChangeBounds(ALeft, ATop, AWidth, AHeight: Integer;
  KeepBase: Boolean);
begin
  inherited ChangeBounds(ALeft, ATop, AWidth, AHeight, KeepBase);
  Look;
end;

const
  GroupW = 100;
  GroupGap = 9;   // the page's inter-group gap at 96 PPI

{ A page AWidth wide with three 100-px groups, laid out once; the groups come back in visual
  order, the ones that did not fit last. }
function MakeGroupPage(AForm: TForm; AWidth: Integer; out A, B, C: TTyRibbonGroup;
  AGroupOwner: TComponent = nil; AOwnGroups: Boolean = True;
  AGroupClass: TRibbonGroupClass = nil): TRibbonPageAccess;
var
  g: array[0..2] of TTyRibbonGroup;
  i, j: Integer;
  t: TTyRibbonGroup;
begin
  if AGroupClass = nil then AGroupClass := TTyRibbonGroup;
  Result := TRibbonPageAccess.Create(AForm);
  Result.Parent := AForm;
  Result.Align := alNone;
  Result.Font.PixelsPerInch := 96;
  Result.SetBounds(0, 0, AWidth, 100);
  Result.Visible := True;
  for i := 0 to 2 do
  begin
    if AOwnGroups then g[i] := AGroupClass.Create(AForm)
    else g[i] := AGroupClass.Create(AGroupOwner);
    g[i].Parent := Result;
    g[i].Width := GroupW;
  end;
  Result.Lay;
  for i := 1 to 2 do
    for j := i downto 1 do
      if (Ord(not g[j].Visible) * 100000 + g[j].Left)
         < (Ord(not g[j - 1].Visible) * 100000 + g[j - 1].Left) then
      begin
        t := g[j]; g[j] := g[j - 1]; g[j - 1] := t;
      end;
  A := g[0]; B := g[1]; C := g[2];
end;

procedure TRibbonTest.HandleChange(Sender: TObject);
begin
  Inc(FChanged);
end;

procedure TRibbonTest.GroupContentRectSubtractsBand;
var R: TRect;
begin
  // 96x80 group, 18px caption band -> content is 96 x 62.
  R := TyRibbonGroupContentRect(96, 80, 18);
  AssertEquals('left', 0, R.Left);
  AssertEquals('top', 0, R.Top);
  AssertEquals('width', 96, R.Right);
  AssertEquals('height above band', 80 - 18, R.Bottom);
end;

procedure TRibbonTest.DesignHitTestPassesPageTabsNotFileChrome;
// Ribbon side of the designer tab-click story: real page tabs answer the designer
// hit-test (so clicking them in the designer switches the page), while the File
// pseudo-tab keeps answering 0 -- it lives in x < HeaderLeftInset, outside the base's
// tab rects, so a designer click there still just selects the ribbon (no backstage
// mis-trigger). The collapse chevron and KeyTip chips sit outside the tab rects too.
var
  Rib: TTyRibbon;
  Pt: TPoint;
  res: PtrInt;
begin
  Rib := TTyRibbon.Create(nil);
  try
    Rib.Font.PixelsPerInch := 96;
    Rib.SetBounds(0, 0, 600, 140);
    Rib.FileTab := True;
    Rib.AddPage('Home');
    Rib.AddPage('Insert');
    TRibbonDesignAccess(Rib).SetDesigning(True);

    Pt := Rib.TabRect(0).CenterPoint;
    AssertTrue('fixture: the first page tab starts past the File tab',
      Pt.X > Rib.FileTabWidth);
    res := Rib.Perform(CM_DESIGNHITTEST, 0, PtrInt((Pt.Y shl 16) or (Pt.X and $FFFF)));
    AssertEquals('a page tab answers the designer hit-test', 1, res);

    Pt := Point(Rib.FileTabWidth div 2, Pt.Y);
    res := Rib.Perform(CM_DESIGNHITTEST, 0, PtrInt((Pt.Y shl 16) or (Pt.X and $FFFF)));
    AssertEquals('the File pseudo-tab stays designer-owned', 0, res);
  finally
    Rib.Free;
  end;
end;

procedure TRibbonTest.GroupContentRectClampsBand;
var R: TRect;
begin
  // A band taller than the group clamps to the height (empty content, not negative).
  R := TyRibbonGroupContentRect(50, 10, 30);
  AssertEquals('clamped bottom', 0, R.Bottom);
  R := TyRibbonGroupContentRect(50, 40, -5);   // negative band clamps to 0
  AssertEquals('neg band -> full height', 40, R.Bottom);
end;

procedure TRibbonTest.TypeKeys;
var
  Rib: TTyRibbon;
  Grp: TTyRibbonGroup;
begin
  Rib := TTyRibbon.Create(nil);
  Grp := TTyRibbonGroup.Create(nil);
  try
    AssertEquals('ribbon typeKey', 'TyRibbon', (Rib as ITyStyleable).GetStyleTypeKey);
    AssertEquals('group typeKey', 'TyRibbonGroup', (Grp as ITyStyleable).GetStyleTypeKey);
  finally
    Grp.Free;
    Rib.Free;
  end;
end;

procedure TRibbonTest.AddPageGrowsCountAndActivates;
var
  Rib: TTyRibbon;
  P1, P2: TTyRibbonPage;
begin
  Rib := TTyRibbon.Create(nil);
  try
    AssertEquals('empty', 0, Rib.PageCount);
    AssertEquals('no active index', -1, Rib.ActivePageIndex);
    P1 := Rib.AddPage('Home');
    AssertEquals('one page', 1, Rib.PageCount);
    AssertEquals('first auto-active', 0, Rib.ActivePageIndex);
    AssertTrue('active page is P1', Rib.ActivePage = P1);
    P2 := Rib.AddPage('Insert');
    AssertEquals('two pages', 2, Rib.PageCount);
    AssertEquals('active stays 0', 0, Rib.ActivePageIndex);
    Rib.ActivePage := P2;
    AssertEquals('active moved to 1', 1, Rib.ActivePageIndex);
  finally
    Rib.Free;   // owns P1/P2 (created with Owner=Rib when Rib.Owner=nil)
  end;
end;

procedure TRibbonTest.TabCaptionFollowsPages;
var
  Rib: TTyRibbon;
begin
  Rib := TTyRibbon.Create(nil);
  try
    Rib.AddPage('Home');
    Rib.AddPage('View');
    AssertEquals('tab count = page count', 2, Rib.TabCount);
    AssertEquals('cap 0', 'Home', Rib.TabCaption(0));
    AssertEquals('cap 1', 'View', Rib.TabCaption(1));
  finally
    Rib.Free;
  end;
end;

procedure TRibbonTest.RemovePageReindexesActive;
var
  Rib: TTyRibbon;
begin
  Rib := TTyRibbon.Create(nil);
  try
    Rib.AddPage('A'); Rib.AddPage('B'); Rib.AddPage('C');
    Rib.ActivePageIndex := 2;   // C active
    Rib.RemovePage(0);          // drop A -> active clamps down to index 1 (C)
    AssertEquals('count', 2, Rib.PageCount);
    AssertEquals('active reindexed', 1, Rib.ActivePageIndex);
    AssertEquals('cap 0 now B', 'B', Rib.TabCaption(0));
  finally
    Rib.Free;
  end;
end;

procedure TRibbonTest.RemoveActivePageFiresOnChange;
var
  Rib: TTyRibbon;
begin
  Rib := TTyRibbon.Create(nil);
  try
    Rib.AddPage('A'); Rib.AddPage('B'); Rib.AddPage('C');
    Rib.ActivePageIndex := 2;      // C active
    Rib.OnChange := @HandleChange;
    FChanged := 0;
    Rib.RemovePage(2);             // remove the ACTIVE page -> active becomes B -> OnChange fires
    AssertEquals('OnChange fired when the active page was removed', 1, FChanged);
    // Now [A, B] with B active (index 1). Removing A shifts B's index but keeps the
    // SAME active page object -> no OnChange (matches TTyPageControl).
    FChanged := 0;
    Rib.RemovePage(0);
    AssertEquals('no OnChange when the active page object is unchanged', 0, FChanged);
  finally
    Rib.Free;
  end;
end;

procedure TRibbonTest.ContextPageHiddenUntilContextShown;
var
  Rib: TTyRibbon;
  Ctx: TTyRibbonPage;
begin
  Rib := TTyRibbon.Create(nil);
  try
    Rib.AddPage('Home');            // always visible
    Ctx := Rib.AddPage('Table Tools');
    Ctx.Context := 'table';         // contextual — hidden while 'table' inactive
    AssertEquals('only the normal tab shows', 1, Rib.TabCount);
    AssertFalse('table context inactive', Rib.IsContextActive('table'));
    Rib.ShowContext('table');
    AssertTrue('table context active', Rib.IsContextActive('table'));
    AssertEquals('contextual tab now shows', 2, Rib.TabCount);
    AssertEquals('contextual caption', 'Table Tools', Rib.TabCaption(1));
    Rib.HideContext('table');
    AssertEquals('contextual tab hidden again', 1, Rib.TabCount);
  finally
    Rib.Free;
  end;
end;

procedure TRibbonTest.HidingActiveContextReanchorsAndFires;
var
  Rib: TTyRibbon;
  Home, Ctx: TTyRibbonPage;
begin
  FChanged := 0;
  Rib := TTyRibbon.Create(nil);
  try
    Home := Rib.AddPage('Home');
    Ctx := Rib.AddPage('Ctx');
    Ctx.Context := 'x';
    Rib.ShowContext('x');           // now [Home, Ctx] both visible
    Rib.ActivePage := Ctx;          // activate the contextual page
    AssertTrue('ctx active', Rib.ActivePage = Ctx);
    Rib.OnChange := @HandleChange;
    FChanged := 0;
    Rib.HideContext('x');           // the active contextual tab disappears
    AssertEquals('active re-anchored to Home', PtrInt(Home), PtrInt(Rib.ActivePage));
    AssertEquals('only Home visible', 1, Rib.TabCount);
    AssertEquals('OnChange fired on active-context hide', 1, FChanged);
  finally
    Rib.Free;
  end;
end;

procedure TRibbonTest.SettingContextHidesTabWhenInactive;
var
  Rib: TTyRibbon;
  P: TTyRibbonPage;
begin
  Rib := TTyRibbon.Create(nil);
  try
    Rib.AddPage('Home');
    P := Rib.AddPage('Maybe');
    AssertEquals('both visible', 2, Rib.TabCount);
    P.Context := 'ctx';             // becomes contextual, context inactive -> hides
    AssertEquals('contextual page hidden', 1, Rib.TabCount);
    P.Context := '';                // back to a normal always-visible tab
    AssertEquals('visible again', 2, Rib.TabCount);
  finally
    Rib.Free;
  end;
end;

procedure TRibbonTest.OverflowCountCollapsesTrailingGroups;
begin
  // 3 groups of natural width 100, collapsed button = 30.
  AssertEquals('all fit -> 0', 0, TyRibbonOverflowCount([100, 100, 100], 400, 30));
  AssertEquals('collapse 1 -> fits', 1, TyRibbonOverflowCount([100, 100, 100], 250, 30));
  AssertEquals('collapse all 3', 3, TyRibbonOverflowCount([100, 100, 100], 150, 30));
  AssertEquals('exactly fits -> 0', 0, TyRibbonOverflowCount([100, 100, 100], 300, 30));
  AssertEquals('empty -> 0', 0, TyRibbonOverflowCount([], 100, 30));
end;

procedure TRibbonTest.VisibleGroupCountFits;
begin
  // 3 groups of 100; how many LEADING groups fit in the available width.
  AssertEquals('all fit', 3, TyRibbonVisibleGroupCount([100, 100, 100], 300));
  AssertEquals('two fit', 2, TyRibbonVisibleGroupCount([100, 100, 100], 250));
  AssertEquals('one fits', 1, TyRibbonVisibleGroupCount([100, 100, 100], 150));
  AssertEquals('always at least one', 1, TyRibbonVisibleGroupCount([100, 100, 100], 10));
  AssertEquals('empty -> 0', 0, TyRibbonVisibleGroupCount([], 300));
end;

procedure TRibbonTest.CollapseRectAtRightEnd;
var R: TRect;
begin
  // A TabH-square at the right end of a TabH-tall strip.
  R := TyRibbonCollapseRect(300, 28);
  AssertEquals('left', 300 - 28, R.Left);
  AssertEquals('top', 0, R.Top);
  AssertEquals('right', 300, R.Right);
  AssertEquals('bottom', 28, R.Bottom);
  // Too narrow to hold the button -> empty (no negative rect).
  R := TyRibbonCollapseRect(20, 28);
  AssertTrue('empty when narrower than the button', (R.Right - R.Left) <= 0);
  R := TyRibbonCollapseRect(0, 28);
  AssertTrue('empty at zero width', (R.Right - R.Left) <= 0);
end;

procedure TRibbonTest.MinimizedCollapsesAndRestoresHeight;
var
  Rib: TTyRibbon;
  Full: Integer;
begin
  Rib := TTyRibbon.Create(nil);
  try
    Full := Rib.Height;                 // 118 by default
    Rib.Minimized := True;
    AssertTrue('minimized shrinks the height', Rib.Height < Full);
    Rib.Minimized := False;
    AssertEquals('restored to the full height', Full, Rib.Height);
  finally
    Rib.Free;
  end;
end;

procedure TRibbonTest.FileTabRoundTripAndDefaults;
var Rib: TTyRibbon;
begin
  Rib := TTyRibbon.Create(nil);
  try
    AssertFalse('File tab off by default', Rib.FileTab);
    { English, and a LITERAL rather than a resourcestring. It used to be a hardcoded
      Chinese caption, which an English application had no way to avoid. It is not a
      resourcestring for the same reason TTyDateTimePicker.TextForNullDate is not: a
      property default that follows the locale makes the .lfm a form writes depend on the
      language it was saved under. A localised File tab comes from the designer -- the
      property is TCaption now, so LCL's form translator walks it -- or from assigning a
      resourcestring in code. }
    AssertEquals('default caption', 'File', Rib.FileTabCaption);
    AssertEquals('default width', 52, Rib.FileTabWidth);
    Rib.FileTab := True;
    Rib.FileTabCaption := 'File';
    Rib.FileTabWidth := 60;
    AssertTrue('File tab on', Rib.FileTab);
    AssertEquals('caption set', 'File', Rib.FileTabCaption);
    AssertEquals('width set', 60, Rib.FileTabWidth);
  finally
    Rib.Free;
  end;
end;

procedure TRibbonTest.DefaultAligns;
var
  Rib: TTyRibbon;
  Grp: TTyRibbonGroup;
begin
  Rib := TTyRibbon.Create(nil);
  Grp := TTyRibbonGroup.Create(nil);
  try
    AssertTrue('ribbon docks top', Rib.Align = alTop);
    AssertTrue('group flows left', Grp.Align = alLeft);
  finally
    Grp.Free;
    Rib.Free;
  end;
end;

{ A page that leaves a ribbon -- for another ribbon, for no parent, or by being freed while it has
  a different owner (no owner broadcast reaches the ribbon then) -- leaves its page list. It used
  to stay counted, tabbed and handed out by Pages[], and the freed one was read through on the
  next caption lookup. Lending a page to the ribbon's own minimised fly-out is not leaving: it
  comes back to the same place in the list. }
procedure TRibbonTest.APageThatLeavesIsForgotten;
var
  form: TForm;
  ra, rb: TTyRibbon;
  home, p, orphan: TTyRibbonPage;
  fly: TTyPopupSurface;
  i: Integer;
  s: string;
begin
  form := TForm.CreateNew(nil);
  try
    ra := TTyRibbon.Create(form);
    ra.Parent := form;
    rb := TTyRibbon.Create(form);
    rb.Parent := form;
    home := ra.AddPage('Home');
    p := ra.AddPage('Insert');
    p.Parent := rb;
    AssertEquals('moved to another ribbon: the old one forgets it', 1, ra.PageCount);
    AssertEquals('and the new one has it', 1, rb.PageCount);
    AssertEquals('the old ribbon shows one tab', 1, ra.TabCount);
    p.Parent := nil;
    AssertEquals('taken out of a ribbon: forgotten', 0, rb.PageCount);
    p.Free;
    orphan := TTyRibbonPage.Create(nil);
    orphan.Caption := 'Orphan';
    orphan.Parent := ra;
    ra.ActivePage := orphan;
    AssertEquals('an ownerless page joins', 2, ra.PageCount);
    orphan.Free;
    AssertEquals('freed with another owner: it leaves all the same', 1, ra.PageCount);
    AssertTrue('the page that stays is the active one', ra.ActivePage = home);
    s := '';
    for i := 0 to ra.TabCount - 1 do
      s := s + ra.TabCaption(i) + ';';
    AssertEquals('every tab reads a live page', 'Home;', s);
    { The minimised ribbon flies its active page out in a popup it owns, re-parenting the page
      there until the popup closes (TTyRibbon.ShowFlyout). }
    ra.AddPage('View');
    fly := TTyPopupSurface.CreateNew(ra);
    fly.AdoptContent(home);
    AssertTrue('precondition: the page is in the fly-out', home.Parent = fly);
    AssertEquals('lent to the ribbon''s fly-out: still the ribbon''s page', 2, ra.PageCount);
    AssertTrue('in its place', ra.Pages[0] = home);
    fly.ReleaseContent;
    AssertTrue('back home', home.Parent = ra);
    AssertEquals('and counted once', 2, ra.PageCount);
  finally
    form.Free;
  end;
end;

function RibbonFormText(AForm: TForm): string;
var ms, ts: TMemoryStream; L: TStringList;
begin
  ms := TMemoryStream.Create;
  ts := TMemoryStream.Create;
  L := TStringList.Create;
  try
    ms.WriteComponent(AForm);
    ms.Position := 0;
    ObjectBinaryToText(ms, ts);
    ts.Position := 0;
    L.LoadFromStream(ts);
    Result := L.Text;
  finally
    L.Free;
    ts.Free;
    ms.Free;
  end;
end;

function RibbonFormFromText(const AText: string): TForm;
var ts: TStringStream; bs: TMemoryStream;
begin
  Result := TForm.CreateNew(nil);
  ts := TStringStream.Create(AText);
  bs := TMemoryStream.Create;
  try
    ObjectTextToBinary(ts, bs);
    bs.Position := 0;
    bs.ReadComponent(Result);
  finally
    bs.Free;
    ts.Free;
  end;
end;

{ A ribbon saved minimised stores its COLLAPSED height, so the expanded one is not in the form. It
  used to be read back as the height to expand to, and expanding showed only the tab strip; it now
  opens to the height a new ribbon has. A form that gives the full height (written by hand, or
  saved before the collapse) keeps it. (#23) }
procedure TRibbonTest.AMinimisedRibbonReadBackExpandsToABand;
var
  src, back, fresh: TForm;
  rb, typed: TTyRibbon;
  s: string;
  freshH: Integer;
begin
  src := TForm.CreateNew(nil);
  back := nil;
  fresh := TForm.CreateNew(nil);
  try
    src.Name := 'F';
    rb := TTyRibbon.Create(src);
    rb.Name := 'Rb';
    rb.Parent := src;
    rb.Height := 150;
    rb.TabHeight := 44;
    freshH := TTyRibbon.Create(fresh).Height;
    { The full height in the form: the expanded ribbon's text with Minimized put in. }
    s := RibbonFormText(src);
    AssertTrue('precondition: TabHeight streams', Pos('TabHeight = 44', s) > 0);
    s := StringReplace(s, 'TabHeight = 44', 'TabHeight = 44' + LineEnding + '    Minimized = True', []);
    back := RibbonFormFromText(s);
    typed := back.FindComponent('Rb') as TTyRibbon;
    AssertTrue('full height in the form: read back minimised', typed.Minimized);
    AssertEquals('full height in the form: collapsed to its TabHeight',
      MulDiv(44, typed.Font.PixelsPerInch, 96), typed.Height);
    typed.Minimized := False;
    AssertEquals('full height in the form: expands back to it', 150, typed.Height);
    FreeAndNil(back);
    { Saved minimised: the form stores the collapsed height. }
    rb.Minimized := True;
    AssertEquals('precondition: minimised to its strip', MulDiv(44, rb.Font.PixelsPerInch, 96),
      rb.Height);
    back := RibbonFormFromText(RibbonFormText(src));
    typed := back.FindComponent('Rb') as TTyRibbon;
    AssertTrue('read back minimised', typed.Minimized);
    AssertEquals('TabHeight read back', 44, typed.TabHeight);
    AssertEquals('collapsed to that TabHeight', MulDiv(44, typed.Font.PixelsPerInch, 96),
      typed.Height);
    typed.Minimized := False;
    AssertEquals('expanding shows the band, at a new ribbon''s height', freshH, typed.Height);
  finally
    fresh.Free;
    back.Free;
    src.Free;
  end;
end;

procedure TRibbonTest.APageForgetsAFreedGroup;
var
  form: TForm;
  page: TRibbonPageAccess;
  a, b, c: TTyRibbonGroup;
begin
  form := TForm.CreateNew(nil);
  try
    page := MakeGroupPage(form, 600, a, b, c);
    AssertEquals('precondition: the third group is third', 2 * (GroupW + GroupGap), c.Left);
    b.Free;
    page.Lay;
    AssertEquals('the freed group leaves the layout: the third moves up', GroupW + GroupGap, c.Left);
    AssertEquals('the first stays first', 0, a.Left);
  finally
    form.Free;
  end;
end;

procedure TRibbonTest.AGroupAddedLaterGoesLast;
var
  form: TForm;
  page: TRibbonPageAccess;
  a, b, c, d: TTyRibbonGroup;
begin
  form := TForm.CreateNew(nil);
  try
    page := MakeGroupPage(form, 600, a, b, c);
    d := TTyRibbonGroup.Create(form);
    d.Parent := page;
    d.Width := GroupW;
    page.Lay;
    AssertEquals('the added group goes after the others', 3 * (GroupW + GroupGap), d.Left);
    AssertEquals('instead of on top of the first', 0, a.Left);
    AssertTrue('and is shown', d.Visible);
  finally
    form.Free;
  end;
end;

procedure TRibbonTest.AHiddenGroupStaysHidden;
var
  form: TForm;
  page: TRibbonPageAccess;
  a, b, c: TTyRibbonGroup;
begin
  form := TForm.CreateNew(nil);
  try
    page := MakeGroupPage(form, 600, a, b, c);
    b.Visible := False;
    page.Lay;
    AssertFalse('a group the application hid stays hidden', b.Visible);
    AssertEquals('and takes no room', GroupW + GroupGap, c.Left);
  finally
    form.Free;
  end;
end;

procedure TRibbonTest.AnOverflowedGroupComesBackWithRoom;
var
  form: TForm;
  page: TRibbonPageAccess;
  a, b, c: TTyRibbonGroup;
begin
  form := TForm.CreateNew(nil);
  try
    page := MakeGroupPage(form, 600, a, b, c);
    page.Width := 250;
    page.Lay;
    AssertFalse('precondition: the third group does not fit', c.Visible);
    page.Width := 600;
    page.Lay;
    AssertTrue('with room again it comes back', c.Visible);
    AssertEquals('in its place', 2 * (GroupW + GroupGap), c.Left);
  finally
    form.Free;
  end;
end;

procedure TRibbonTest.AGroupHiddenWhileOverflowedStaysHidden;
var
  form: TForm;
  page: TRibbonPageAccess;
  a, b, c: TTyRibbonGroup;
begin
  form := TForm.CreateNew(nil);
  try
    page := MakeGroupPage(form, 600, a, b, c);
    page.Width := 250;
    page.Lay;
    AssertFalse('precondition: the third group does not fit', c.Visible);
    c.Visible := False;   // the application hides it too
    page.Width := 600;
    page.Lay;
    AssertFalse('it stays hidden when room comes back', c.Visible);
  finally
    form.Free;
  end;
end;

type
  TComponentAccess = class(TComponent);

{ How often the form is written with a hidden control, the page aside: that one is hidden by default. }
function WrittenHidden(AForm: TForm): Integer;
var
  bin: TMemoryStream;
  txt: TStringStream;
  s: string;
begin
  bin := TMemoryStream.Create;
  txt := TStringStream.Create('');
  try
    bin.WriteComponent(AForm);
    bin.Position := 0;
    ObjectBinaryToText(bin, txt);
    s := txt.DataString;
    Result := (Length(s) - Length(StringReplace(s, 'Visible = False', '', [rfReplaceAll])))
      div Length('Visible = False');
  finally
    txt.Free;
    bin.Free;
  end;
end;

{ The page hid the groups that do not fit by their Visible in the designer, too, and there that is
  written into the form: opened again they were gone. }
procedure TRibbonTest.TheDesignerLeavesVisibleAlone;
var
  form: TForm;
  page: TRibbonPageAccess;
  a, b, c: TTyRibbonGroup;
  i: Integer;
  more: TControl;
begin
  form := TForm.CreateNew(nil);
  try
    TComponentAccess(form).SetDesigning(True, True);
    page := MakeGroupPage(form, 600, a, b, c);
    page.Width := 150;
    page.Lay;
    AssertEquals('none is written as hidden', 0, WrittenHidden(form));
    more := nil;
    for i := 0 to page.ControlCount - 1 do
      if page.Controls[i] is TTyButton then more := page.Controls[i];
    AssertTrue('the button says that some do not fit', (more <> nil) and more.Visible);
    AssertEquals('it is after the first', a.Left + GroupW + GroupGap, more.Left);
    AssertEquals('the others go on after it', more.Left + more.Width, b.Left);
    AssertEquals('one after the other', b.Left + GroupW + GroupGap, c.Left);
    page.Width := 600;
    page.Lay;
    AssertEquals('wide enough: one after the other', a.Left + GroupW + GroupGap, b.Left);
    AssertFalse('and no button', more.IsControlVisible);
    b.Visible := False;   // in the Object Inspector
    page.Width := 150;
    page.Lay;
    page.Width := 600;
    page.Lay;
    AssertEquals('one hidden there is, and stays so', 1, WrittenHidden(form));
    AssertFalse('that one', b.Visible);
  finally
    form.Free;
  end;
end;

{ LCL gives all groups past the end of the page the same Left at the first layout. Which of them
  comes first was the order they were created in, and the designer would write that into the form. }
procedure TRibbonTest.GroupsPastTheEndKeepTheirOrder;
var
  form: TForm;
  ribbon: TTyRibbon;
  page: TTyRibbonPage;
  g: array[0..4] of TTyRibbonGroup;
  i, designing: Integer;
begin
  for designing := 0 to 1 do
  begin
    form := TForm.CreateNew(nil);
    try
      if designing = 1 then TComponentAccess(form).SetDesigning(True, True);
      form.SetBounds(20000, 100, 200, 200);
      form.DisableAutoSizing;
      try
        ribbon := TTyRibbon.Create(form);
        ribbon.Align := alTop;
        ribbon.Parent := form;
        page := ribbon.AddPage('Home');
        for i := 4 downto 0 do
        begin
          g[i] := TTyRibbonGroup.Create(form);
          g[i].SetBounds(i * 90, 0, 90, 90);
          g[i].Parent := page;
        end;
      finally
        form.EnableAutoSizing;
      end;
      form.Visible := True;
      form.Width := 900;
      Application.ProcessMessages;
      for i := 1 to 4 do
        AssertTrue(Format('designing %d: group %d is after the one before it', [designing, i]),
          g[i].Left > g[i - 1].Left);
    finally
      form.Free;
    end;
  end;
end;

procedure TRibbonTest.AGroupMovedAwayIsForgotten;
var
  form: TForm;
  page: TRibbonPageAccess;
  a, b, c: TTyRibbonGroup;
begin
  form := TForm.CreateNew(nil);
  try
    page := MakeGroupPage(form, 600, a, b, c);
    b.Parent := form;
    page.Lay;
    AssertEquals('the group moved away leaves the layout', GroupW + GroupGap, c.Left);
  finally
    form.Free;
  end;
end;

{ The fly-out is a real window. The console runner never calls Application.Initialize, so
  CreateHandle fails with 1407 without this; lazy, the pattern test.base uses. }
var
  WidgetSetReady: Boolean = False;

procedure NeedWidgetSet;
begin
  if WidgetSetReady then Exit;
  Forms.Application.Initialize;
  WidgetSetReady := True;
end;

procedure TRibbonTest.AGroupFreedInTheFlyOutIsForgotten;
var
  form: TForm;
  page: TRibbonPageAccess;
  a, b, c: TTyRibbonGroup;
  i: Integer;
  more: TTyButton;
  fly: TTyPopupSurface;
begin
  NeedWidgetSet;
  form := TForm.CreateNew(nil);
  a := nil;
  b := nil;
  try
    { Owned by no one, so only the page's own free notice can tell it. }
    page := MakeGroupPage(form, 250, a, b, c, nil, False);
    AssertFalse('precondition: the third group does not fit', c.Visible);
    more := nil;
    for i := 0 to page.ControlCount - 1 do
      if page.Controls[i] is TTyButton then more := TTyButton(page.Controls[i]);
    AssertNotNull('precondition: the more button is there', more);
    more.Click;
    fly := nil;
    for i := 0 to page.ComponentCount - 1 do
      if page.Components[i] is TTyPopupSurface then fly := TTyPopupSurface(page.Components[i]);
    AssertNotNull('precondition: the fly-out was made', fly);
    AssertSame('precondition: the fly-out holds the third group', TWinControl(fly), c.Parent);
    c.Free;
    fly.ClosePopup;
    page.Width := 600;
    page.Lay;
    AssertEquals('the other two are laid out without it', GroupW + GroupGap, b.Left);
    AssertTrue('and shown', b.Visible);
  finally
    form.Free;
    a.Free;
    b.Free;
  end;
end;

function MoreButtonOf(APage: TTyRibbonPage): TTyButton;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to APage.ControlCount - 1 do
    if APage.Controls[i] is TTyButton then Result := TTyButton(APage.Controls[i]);
end;

function FlyOutOf(APage: TTyRibbonPage): TTyPopupSurface;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to APage.ComponentCount - 1 do
    if APage.Components[i] is TTyPopupSurface then Result := TTyPopupSurface(APage.Components[i]);
end;

{ A page 150 px wide has room for one of its three groups: the More fly-out takes two. }
procedure TRibbonTest.MoreTakesTheGroupsOutInOnePagePass;
var
  form: TLayoutCountForm;
  page: TRibbonPageAccess;
  a, b, c: TTyRibbonGroup;
  fly: TTyPopupSurface;
begin
  NeedWidgetSet;
  form := TLayoutCountForm.CreateNew(nil);
  try
    page := MakeGroupPage(form, 150, a, b, c, nil, True, TWatchedGroup);
    AssertFalse('precondition: the second group does not fit', b.Visible);
    AssertFalse('precondition: nor the third', c.Visible);
    AssertNotNull('precondition: the more button is there', MoreButtonOf(page));
    form.Passes := 0;
    MoreButtonOf(page).Click;
    fly := FlyOutOf(page);
    AssertNotNull('the fly-out was made', fly);
    AssertSame('it holds the second group', TWinControl(fly), b.Parent);
    AssertSame('and the third', TWinControl(fly), c.Parent);
    AssertTrue('both show there', b.Visible and c.Visible);
    // Each group leaving was a page layout pass of its own, and on screen each pass -- the
    // fly-out not up yet -- hid again the groups already in it: only the last one showed.
    AssertEquals('the page lays out once, with the fly-out up', 1, form.Passes);
    fly.ClosePopup;
  finally
    form.Free;
  end;
end;

procedure TRibbonTest.TheGroupsGoBackHiddenInOnePagePass;
var
  form: TLayoutCountForm;
  page: TRibbonPageAccess;
  a, b, c: TTyRibbonGroup;
  fly: TTyPopupSurface;
begin
  NeedWidgetSet;
  form := TLayoutCountForm.CreateNew(nil);
  try
    page := MakeGroupPage(form, 150, a, b, c, nil, True, TWatchedGroup);
    MoreButtonOf(page).Click;
    fly := FlyOutOf(page);
    AssertSame('precondition: the fly-out holds the second group', TWinControl(fly), b.Parent);
    AssertSame('precondition: and the third', TWinControl(fly), c.Parent);
    // Neither has room on the page, so there is no place there it may show.
    TWatchedGroup(b).Home := page;
    TWatchedGroup(c).Home := page;
    TWatchedGroup(b).Watching := True;
    TWatchedGroup(c).Watching := True;
    form.Passes := 0;
    fly.ClosePopup;
    // They went back still showing -- on the page, for a moment, at the place each held in
    // the fly-out -- and the page laid itself out after every group, and once more at the end.
    AssertEquals('the second group never showed on the page as it came back',
      0, TWatchedGroup(b).ShownOnHome);
    AssertEquals('nor the third', 0, TWatchedGroup(c).ShownOnHome);
    AssertEquals('the page lays out once, with the groups back', 1, form.Passes);
    AssertSame('back on the page', TWinControl(page), b.Parent);
    AssertSame('both of them', TWinControl(page), c.Parent);
    AssertFalse('still no room: hidden', b.Visible or c.Visible);
    TWatchedGroup(b).Watching := False;
    TWatchedGroup(c).Watching := False;
    page.Width := 600;
    page.Lay;
    AssertTrue('and still the page''s to show again: with room they come back',
      b.Visible and c.Visible);
  finally
    form.Free;
  end;
end;


type
  { #667: the ribbon on a form at 150 % while the primary monitor is at 100 %. }
  TRibbonScaleTest = class(TTestCase)
  private
    FForm: TForm;
    FRibbon: TTyRibbon;
    FPage: TTyRibbonPage;
    FButtons: array[0..2] of TTyButton;
    FNarrow: array[0..2] of TTyButton;
    procedure ClickTheTab;
    function PageWindow: TTyPopupSurface;
    procedure CheckButton(const AWhat: string; AIndex: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheMoreWindowKeepsTheGroupsTheirSize;
    procedure TestTheMinimizedRibbonsPageKeepsItsSize;
    procedure TestTheFormScaledWhileTheMoreWindowIsUp;
    procedure TestAMinimizedRibbonsFullHeightIsScaledToo;
    procedure TestAMinimizedRibbonOfAFormDesignedAtAnotherScale;
  end;

procedure TRibbonScaleTest.SetUp;
var
  i: Integer;
  g: TTyRibbonGroup;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(20000, 100, 420, 300);
  FRibbon := TTyRibbon.Create(FForm);
  FRibbon.Parent := FForm;
  FRibbon.Align := alTop;
  FRibbon.Height := 130;
  FPage := FRibbon.AddPage('Home');
  for i := 0 to High(FButtons) do
  begin
    g := TTyRibbonGroup.Create(FForm);
    g.Parent := FPage;
    g.Align := alLeft;
    g.Left := i * 200;
    g.Width := 180;
    FButtons[i] := TTyButton.Create(FForm);
    FButtons[i].Parent := g;
    FButtons[i].SetBounds(8, 10, 78, 30);
    FButtons[i].Caption := IntToStr(i);
    g.Height := 100;   // as high as the page makes it: what is held at its bottom goes by that
    FNarrow[i] := TTyButton.Create(FForm);
    FNarrow[i].Parent := g;
    FNarrow[i].SetBounds(8, 44, 10, 24);   // its caption makes it wider
    FNarrow[i].Anchors := [akLeft, akBottom];
    FNarrow[i].Caption := 'Properties';
  end;
end;

procedure TRibbonScaleTest.TearDown;
begin
  EndMonitorScale;
  FreeAndNil(FForm);
end;

procedure TRibbonScaleTest.ClickTheTab;
var
  x, y: Integer;
begin
  x := MulDiv(30, FRibbon.Font.PixelsPerInch, 96);
  y := MulDiv(14, FRibbon.Font.PixelsPerInch, 96);
  FRibbon.Perform(LM_LBUTTONDOWN, 1, MakeLParam(x, y));
  FRibbon.Perform(LM_LBUTTONUP, 0, MakeLParam(x, y));
end;

function TRibbonScaleTest.PageWindow: TTyPopupSurface;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to FRibbon.ComponentCount - 1 do
    if FRibbon.Components[i] is TTyPopupSurface then
      Result := TTyPopupSurface(FRibbon.Components[i]);
end;

procedure TRibbonScaleTest.CheckButton(const AWhat: string; AIndex: Integer);
begin
  AssertEquals(AWhat + ': width', 117, FButtons[AIndex].Width);
  AssertEquals(AWhat + ': height', 45, FButtons[AIndex].Height);
  AssertEquals(AWhat + ': left', 12, FButtons[AIndex].Left);
  AssertEquals(AWhat + ': font', 144, FButtons[AIndex].Font.PixelsPerInch);
end;

procedure TRibbonScaleTest.TestTheMoreWindowKeepsTheGroupsTheirSize;
var
  g: TWinControl;
  fly: TTyPopupSurface;
  w, turn: Integer;
begin
  { The window is made at the primary monitor's scale, as on a real second monitor: it is made
    before it has a place. }
  if not BeginMonitorScale(96) then Exit;
  FForm.Show;
  MoreButtonOf(FPage).Click;
  FlyOutOf(FPage).ClosePopup;
  ChangeMonitorScale(144);
  ScaleFormToMonitor(FForm);
  g := FButtons[2].Parent;
  w := g.Width;
  CheckButton('setup', 2);
  AssertFalse('setup: the third group does not fit', g.Visible);
  for turn := 1 to 2 do
  begin
    MoreButtonOf(FPage).Click;
    fly := FlyOutOf(FPage);
    AssertSame('it is in the window', TWinControl(fly), g.Parent);
    CheckButton('in the window', 2);
    AssertEquals('the group', w, g.Width);
    AssertEquals('the window ends where the group does', g.Left + g.Width, fly.Width);
    fly.ClosePopup;
    AssertSame('it is back', TWinControl(FPage), g.Parent);
    CheckButton('back on the ribbon', 2);
    AssertEquals('the group is as it was', w, g.Width);
  end;
end;

procedure TRibbonScaleTest.TestTheMinimizedRibbonsPageKeepsItsSize;
var
  fly: TTyPopupSurface;
begin
  if not BeginMonitorScale(96) then Exit;
  FForm.Show;
  FRibbon.Minimized := True;
  ClickTheTab;
  AssertNotNull('setup: a click on the tab opens the page', PageWindow);
  PageWindow.ClosePopup;
  ChangeMonitorScale(144);
  ScaleFormToMonitor(FForm);
  ClickTheTab;
  fly := PageWindow;
  AssertSame('setup: it is in the window', TWinControl(fly), FPage.Parent);
  CheckButton('in the window', 0);
  AssertEquals('the window is as wide as the ribbon', FRibbon.Width, fly.Width);
  fly.ClosePopup;
  CheckButton('back on the ribbon', 0);
end;

{ The window is up when the form comes to 150 %: the groups in it are not on the form that is
  scaled then. }
procedure TRibbonScaleTest.TestTheFormScaledWhileTheMoreWindowIsUp;
begin
  if not BeginMonitorScale(96) then Exit;
  FForm.Show;
  MoreButtonOf(FPage).Click;
  AssertSame('setup: it is in the window', TWinControl(FlyOutOf(FPage)), FButtons[2].Parent.Parent);
  ChangeMonitorScale(144);
  ScaleFormToMonitor(FForm);
  FlyOutOf(FPage).ClosePopup;
  CheckButton('stayed on the ribbon', 0);
  CheckButton('back on the ribbon', 2);
  { One no wider than its caption needs, held at the bottom. The LCL puts it there as soon as its
    group shows. }
  FForm.Width := 1000;
  AssertTrue('setup: there is room for all groups', FNarrow[2].Parent.Visible);
  AssertEquals('as narrow as its caption allows', FNarrow[0].Width, FNarrow[2].Width);
  AssertEquals('held at the bottom', FNarrow[0].Top, FNarrow[2].Top);
  AssertEquals('its group is as wide as the first', FButtons[0].Parent.Width,
    FButtons[2].Parent.Width);
end;

{ #669: the height to come back to is not that of any control while the ribbon is minimized. }
procedure TRibbonScaleTest.TestAMinimizedRibbonsFullHeightIsScaledToo;
var
  strip: Integer;
begin
  if not BeginMonitorScale(96) then Exit;
  FForm.Show;
  FRibbon.Minimized := True;
  ChangeMonitorScale(144);
  ScaleFormToMonitor(FForm);
  strip := FRibbon.Height;
  AssertEquals('setup: the strip is scaled', MulDiv(FRibbon.TabHeight, 144, 96), strip);
  ClickTheTab;
  AssertEquals('the page opens as high as it is on the ribbon', 195 - strip, PageWindow.Height);
  PageWindow.ClosePopup;
  FRibbon.Minimized := False;
  AssertEquals('the ribbon at its full height', 195, FRibbon.Height);
  FRibbon.Minimized := True;
  ChangeMonitorScale(96);
  ScaleFormToMonitor(FForm);
  FRibbon.Minimized := False;
  AssertEquals('and back at 100 %', 130, FRibbon.Height);
end;

{ Saved minimized, so its full height is not in the form: it is the theme's, at the scale the form
  is read at, and scaled with the form after that. }
procedure TRibbonScaleTest.TestAMinimizedRibbonOfAFormDesignedAtAnotherScale;
const
  CForm =
    'object Root: TForm'#10 +
    '  Left = 20000'#10 +
    '  Height = 300'#10 +
    '  Top = 100'#10 +
    '  Width = 600'#10 +
    '  DesignTimePPI = 144'#10 +
    '  object Rib: TTyRibbon'#10 +
    '    Left = 0'#10 +
    '    Height = 42'#10 +
    '    Top = 0'#10 +
    '    Width = 600'#10 +
    '    Align = alTop'#10 +
    '    Minimized = True'#10 +
    '  end'#10 +
    'end'#10;
var
  ppi, full: Integer;
  txt: TStringStream;
  bin: TMemoryStream;
  rib: TTyRibbon;
begin
  if not BeginMonitorScale(96) then Exit;
  RegisterClasses([TTyRibbon]);
  rib := TTyRibbon.Create(FForm);
  full := rib.Height;   // what a new one gets, at 100 %
  rib.Free;
  for ppi := 2 to 3 do
  begin
    ChangeMonitorScale(ppi * 48);
    FreeAndNil(FForm);
    FForm := TForm.CreateNew(nil);
    txt := TStringStream.Create(CForm);
    bin := TMemoryStream.Create;
    try
      ObjectTextToBinary(txt, bin);
      bin.Position := 0;
      bin.ReadComponent(FForm);
    finally
      bin.Free;
      txt.Free;
    end;
    ScaleFormToMonitor(FForm);
    FForm.Show;
    rib := FForm.FindComponent('Rib') as TTyRibbon;
    AssertEquals(Format('setup: at %d', [ppi * 48]), ppi * 48, rib.Font.PixelsPerInch);
    rib.Minimized := False;
    AssertEquals(Format('its full height at %d', [ppi * 48]), MulDiv(full, ppi, 2), rib.Height);
  end;
end;

type
  { #177: KeyTips, the gallery's inline row, the app menu's copy, the backstage's keys, and the
    glyph lists edited in place. }
  TRibbon177Test = class(TTestCase)
  private
    FForm: TForm;
    FFileTabs: Integer;
    procedure FileTab(Sender: TObject);
    procedure FormKey(Sender: TObject; var Key: Word; Shift: TShiftState);
    function MakeRibbon: TTyRibbon;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestATapOfAltTogglesTheKeyTips;
    procedure TestAltWithAnotherKeyIsNotATap;
    procedure TestTheKeyTipLettersAndTheFileTab;
    procedure TestTheFormsKeyHandlingIsLeftAlone;
    procedure TestThePickedItemIsOnTheInlineRow;
    procedure TestTheGlyphListsRepaintWhenEdited;
    procedure TestTheAppMenuCopiesTheWholeTree;
    procedure TestTheArrowsWalkTheBackstage;
  end;

  TGallery177 = class(TTyRibbonGallery)
  public
    Invalidations: Integer;
    procedure Invalidate; override;
  end;
  TBackstage177 = class(TTyRibbonBackstage)
  public
    Invalidations: Integer;
    procedure Invalidate; override;
  end;
  TAppMenu177 = class(TTyRibbonAppMenu);

var
  Ribbon177WidgetSet: Boolean = False;

procedure TGallery177.Invalidate;
begin
  Inc(Invalidations);
  inherited Invalidate;
end;

procedure TBackstage177.Invalidate;
begin
  Inc(Invalidations);
  inherited Invalidate;
end;

procedure TRibbon177Test.FileTab(Sender: TObject);
begin
  Inc(FFileTabs);
end;

procedure TRibbon177Test.FormKey(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
end;

procedure TRibbon177Test.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 600, 300);
  FFileTabs := 0;
end;

procedure TRibbon177Test.TearDown;
begin
  FreeAndNil(FForm);
end;

function TRibbon177Test.MakeRibbon: TTyRibbon;
begin
  Result := TTyRibbon.Create(FForm);
  Result.Parent := FForm;
  Result.AddPage('Home');
  Result.AddPage('Insert');
  Result.AddPage('Send');
  Result.ActivePageIndex := 0;
end;

procedure TRibbon177Test.TestATapOfAltTogglesTheKeyTips;
var rb: TTyRibbon; k: Word;
begin
  rb := MakeRibbon;
  k := VK_MENU;
  rb.KeyTipKeyDown(k, [ssAlt]);
  AssertFalse('nothing on the key-down', rb.KeyTipsShowing);
  k := VK_MENU;
  rb.KeyTipKeyDown(k, [ssAlt]);   // the auto-repeat of a held Alt
  AssertFalse('nor on its repeats', rb.KeyTipsShowing);
  rb.AltReleased;
  AssertTrue('a tap shows them, on the release', rb.KeyTipsShowing);
  k := VK_MENU;
  rb.KeyTipKeyDown(k, [ssAlt]);
  rb.AltReleased;
  AssertFalse('another tap hides them', rb.KeyTipsShowing);
end;

procedure TRibbon177Test.TestAltWithAnotherKeyIsNotATap;
var rb: TTyRibbon; k: Word;
begin
  rb := MakeRibbon;
  k := VK_MENU;
  rb.KeyTipKeyDown(k, [ssAlt]);
  k := Ord('S');
  rb.KeyTipKeyDown(k, [ssAlt]);
  AssertEquals('Alt+S is not the S tab''s KeyTip', 0, rb.ActivePageIndex);
  AssertEquals('and the key is left to whoever it is for', Ord('S'), k);
  rb.AltReleased;
  AssertFalse('nor did Alt+S make a tap', rb.KeyTipsShowing);
  rb.ShowKeyTips;
  k := VK_MENU;
  rb.KeyTipKeyDown(k, [ssAlt]);
  k := VK_TAB;
  rb.KeyTipKeyDown(k, [ssAlt]);
  AssertFalse('Alt+Tab takes the KeyTips down', rb.KeyTipsShowing);
end;

procedure TRibbon177Test.TestTheKeyTipLettersAndTheFileTab;
var rb: TTyRibbon; k: Word;
begin
  rb := MakeRibbon;
  rb.FileTab := True;
  rb.FileTabCaption := 'File';
  rb.OnFileTab := @FileTab;
  rb.ShowKeyTips;
  k := Ord('S');
  rb.KeyTipKeyDown(k, []);
  AssertEquals('a plain letter picks its tab', 2, rb.ActivePageIndex);
  AssertFalse('and the KeyTips go', rb.KeyTipsShowing);
  rb.ShowKeyTips;
  k := Ord('F');
  rb.KeyTipKeyDown(k, []);
  AssertEquals('the File tab has a KeyTip too', 1, FFileTabs);
end;

procedure TRibbon177Test.TestTheFormsKeyHandlingIsLeftAlone;
var rb: TTyRibbon;
begin
  if not Ribbon177WidgetSet then
  begin
    Forms.Application.Initialize;
    Ribbon177WidgetSet := True;
  end;
  FForm.KeyPreview := False;
  FForm.OnKeyDown := @FormKey;
  FForm.SetBounds(-4000, -4000, 600, 300);
  FForm.Visible := True;
  rb := MakeRibbon;
  rb.HandleNeeded;
  Forms.Application.ProcessMessages;
  AssertFalse('the form''s KeyPreview is its own', FForm.KeyPreview);
  AssertTrue('and so is its OnKeyDown', TMethod(FForm.OnKeyDown).Data = Pointer(Self));
end;

procedure TRibbon177Test.TestThePickedItemIsOnTheInlineRow;
var g: TGallery177; i, x, hit, lo, hi: Integer;
begin
  g := TGallery177.Create(FForm);
  g.Parent := FForm;
  g.SetBounds(0, 0, 300, 60);
  for i := 0 to 7 do g.Items.Add('Item ' + IntToStr(i));
  g.VisibleColumns := 3;
  g.ItemIndex := 7;
  AssertEquals('the row shows the run the picked item is in', 5, g.InlineFirst);
  lo := MaxInt; hi := -1;
  for x := 0 to g.Width - 1 do
  begin
    hit := g.InlineCellAt(x, g.Height div 2);
    if hit < 0 then Continue;
    if hit < lo then lo := hit;
    if hit > hi then hi := hit;
  end;
  AssertEquals('the row''s cells are items 5..7: first', 5, lo);
  AssertEquals('last, the picked one', 7, hi);
  g.ItemIndex := 1;
  AssertEquals('an item in the first run shows the first run', 0, g.InlineFirst);
end;

procedure TRibbon177Test.TestTheGlyphListsRepaintWhenEdited;
var g: TGallery177; b: TBackstage177; n: Integer;
begin
  g := TGallery177.Create(FForm);
  n := g.Invalidations;
  g.GlyphNames.Add('Star');
  AssertTrue('GlyphNames edited in place repaints the gallery', g.Invalidations > n);
  b := TBackstage177.Create(FForm);
  n := b.Invalidations;
  b.CommandGlyphs.Add('Save');
  AssertTrue('CommandGlyphs edited in place repaints the backstage', b.Invalidations > n);
  n := b.Invalidations;
  b.BottomCommandGlyphs.Add('Exit');
  AssertTrue('and BottomCommandGlyphs', b.Invalidations > n);
end;

procedure TRibbon177Test.TestTheAppMenuCopiesTheWholeTree;
var m: TAppMenu177; pm: TTyPopupMenu; open, recent, hidden, item: TMenuItem;
begin
  pm := TTyPopupMenu.Create(FForm);
  open := NewItem('Open', 0, False, True, nil, 0, '');
  recent := NewItem('Recent', 0, False, True, nil, 0, '');
  recent.Add(NewItem('a.txt', 0, False, True, nil, 0, ''));
  recent.Add(NewItem('b.txt', 0, False, True, nil, 0, ''));
  open.Add(recent);
  pm.Items.Add(open);
  hidden := NewItem('Hidden', 0, False, True, nil, 0, '');
  hidden.Visible := False;
  hidden.Tag := 7;
  hidden.Hint := 'A hint';
  hidden.ShortCut := ShortCut(Ord('S'), [ssCtrl]);
  pm.Items.Add(hidden);
  m := TAppMenu177.Create(FForm);
  m.Commands := pm;
  m.RebuildMenu;
  item := m.DroppedMenuItem(0);
  AssertEquals('the submenu comes along', 1, item.Count);
  AssertEquals('all of it', 2, item.Items[0].Count);
  item := m.DroppedMenuItem(1);
  AssertFalse('Visible', item.Visible);
  AssertEquals('Tag', 7, item.Tag);
  AssertEquals('Hint', 'A hint', item.Hint);
  AssertEquals('ShortCut', Integer(ShortCut(Ord('S'), [ssCtrl])), Integer(item.ShortCut));
end;

procedure TRibbon177Test.TestTheArrowsWalkTheBackstage;
var b: TBackstage177; k: Word;
begin
  b := TBackstage177.Create(FForm);
  b.Commands.Add('New');
  b.Commands.Add('Open');
  b.Commands.Add('-');
  b.Commands.Add('Save');
  k := VK_DOWN; b.KeyDown(k, []);
  AssertEquals('Down from nothing: the first', 0, b.ItemIndex);
  k := VK_DOWN; b.KeyDown(k, []);
  AssertEquals('the next', 1, b.ItemIndex);
  k := VK_DOWN; b.KeyDown(k, []);
  AssertEquals('over the separator', 3, b.ItemIndex);
  k := VK_DOWN; b.KeyDown(k, []);
  AssertEquals('and no further', 3, b.ItemIndex);
  k := VK_UP; b.KeyDown(k, []);
  AssertEquals('Up comes back over it', 1, b.ItemIndex);
  k := VK_HOME; b.KeyDown(k, []);
  AssertEquals('Home', 0, b.ItemIndex);
  k := VK_END; b.KeyDown(k, []);
  AssertEquals('End', 3, b.ItemIndex);
end;

initialization
  RegisterTest(TRibbon177Test);
  RegisterTest(TRibbonScaleTest);
  RegisterTest(TRibbonTest);
end.
