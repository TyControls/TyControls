unit test.controller.parent;
{$mode objfpc}{$H+}

{ #487. The visual parent supplies a theme, but only an explicit Controller
  belongs in the object inspector and in a form file. }
interface
uses
  Classes, SysUtils, Controls, Forms, Graphics, ExtCtrls, Menus, LResources, fpcunit, testregistry,
  tyControls.Controller, tyControls.Base, tyControls.Panel, tyControls.TyLabel,
  tyControls.Frame, tyControls.Form, tyControls.Popup, tyControls.Grid, tyControls.Menu,
  tyControls.Alert, test.danglingrefs;

type
  TParentControllerTest = class(TTestCase)
  private
    FForm: TTyForm;
    FA, FB: TTyStyleController;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestVisualParentNotOwner;
    procedure TestReparentingMovesTheWholeSubtree;
    procedure TestExplicitChoiceAndReset;
    procedure TestFreedControllerRejoinsTheParent;
    procedure TestFrameAndFormScope;
    procedure TestFormChromeAndSurfaceReset;
    procedure TestEqualVersionStyleOverrides;
    procedure TestPlainContainerMovesBetweenThemes;
    procedure TestNestedNativeContainersMoveWithoutTyMessages;
    procedure TestNativeParentDestroyedBeforeChild;
    procedure TestNativeMoveDuringThemeBroadcast;
    procedure TestCachedGridMenuFollowsGrid;
    procedure TestParentCanGoBeforeItsChild;
    procedure TestInheritedControllerIsNotStreamed;
    procedure TestEmbeddedFormFollowsItsHost;
    procedure TestDetachedPopupContent;
    procedure TestAlertOverrideFollowsEqualVersionSwitch;
    procedure TestEmbeddedFormOverrideFollowsEqualVersionSwitch;
    procedure TestEffectiveControllerForTheEditors;
    procedure TestPopupMenuFollowsItsPopupComponent;
    procedure TestNativeMoveAboveTheBridgeIsSeen;
    procedure TestHostInsideANativeChainChangesItsController;
    procedure TestControllerFreedUnderANativeChain;
    procedure TestNativeRootAttachedLater;
    procedure RvDetachReattachAcrossAControllerChange;
    procedure RvAddressReuse;
    procedure TestRandomTreesMatchAFreshResolve;
    procedure TestPopupMenuFallsBackToItsOwner;
    procedure TestBorrowedControllerFreedWhileTheMenuIsOpen;
    procedure TestPopupComponentFreedBeforeTheNextPopup;
  end;

implementation

type
  TScopePanel = class(TTyPanel)
  public
    ReadThemeOnInvalidate: Boolean;
    Changes: Integer;
    procedure Invalidate; override;
  end;
  TScopeLabel = class(TTyLabel)
  public
    Changes: Integer;
    procedure Invalidate; override;
  end;
  TScopeFrame = class(TTyFrame);
  TScopeGrid = class(TTyStringGrid);
  TScopeAlert = class(TTyAlert);
  TScopeView = class(TTyMenuView);

procedure TScopePanel.Invalidate;
begin
  Inc(Changes);
  if ReadThemeOnInvalidate then ActiveController;
  inherited Invalidate;
end;

procedure TScopeLabel.Invalidate;
begin
  Inc(Changes);
  inherited Invalidate;
end;

procedure TParentControllerTest.SetUp;
begin
  FForm := TTyForm.CreateNew(nil);
  FA := TTyStyleController.Create(FForm);
  FB := TTyStyleController.Create(FForm);
  FA.LoadThemeCss(':root { --edge: 3px; --probe: #FF0000; } TyForm { background: #203040; }');
  FB.LoadThemeCss(':root { --edge: 6px; --probe: #00FF00; } TyForm { background: #506070; }');
end;

procedure TParentControllerTest.TearDown;
begin
  FForm.Free;
end;

procedure TParentControllerTest.TestVisualParentNotOwner;
var
  ver: Cardinal;
  scope, child: TScopePanel;
  bridge: TPanel;
  lbl: TScopeLabel;
begin
  scope := TScopePanel.Create(FForm);
  scope.Parent := FForm;
  scope.Controller := FA;
  bridge := TPanel.Create(FForm);
  bridge.Parent := scope;
  child := TScopePanel.Create(FForm);
  child.Parent := bridge;
  lbl := TScopeLabel.Create(FForm);
  lbl.Parent := child;
  AssertSame('windowed, across an LCL panel', FA, child.ActiveController);
  AssertSame('graphic', FA, lbl.ActiveController);
  AssertNull('windowed property stays unset', child.Controller);
  AssertNull('graphic property stays unset', lbl.Controller);
  child.Changes := 0;
  lbl.Changes := 0;
  FA.Changed;
  AssertTrue('windowed listener', child.Changes > 0);
  AssertTrue('graphic listener', lbl.Changes > 0);
  { The host form without a Controller (the default-controller path): a notification there that
    moves no theme re-applies nothing on the form (its key is unchanged), so only a wrong
    registration of the child or the label could count. }
  AssertNull('setup: the form has no Controller', FForm.Controller);
  ver := TyDefaultController.Model.ThemeVersion;
  TyDefaultController.Changed;   // the form's first apply (its key was never taken) repaints all
  child.Changes := 0;
  lbl.Changes := 0;
  TyDefaultController.Changed;
  { what makes the check meaningful, and what keeps the shared controller as other suites
    find it: a notification moves no theme }
  AssertEquals('setup: Changed moves no theme version', ver, TyDefaultController.Model.ThemeVersion);
  AssertEquals('default-controller host: not on the global listener list', 0, child.Changes);
  AssertEquals('default-controller host: nor is the label', 0, lbl.Changes);
  { #568: the form, without a Controller, now follows the default controller itself and its
    re-apply repaints every control on it; given one of its own, only a wrong registration of
    the child or the label could count below. }
  FForm.Controller := FB;
  child.Changes := 0;
  lbl.Changes := 0;
  TyDefaultController.Changed;
  AssertEquals('not on the global listener list', 0, child.Changes);
  AssertEquals('nor is the label', 0, lbl.Changes);
end;

procedure TParentControllerTest.TestReparentingMovesTheWholeSubtree;
var
  a, b, box: TScopePanel;
  lbl: TScopeLabel;
begin
  a := TScopePanel.Create(FForm);
  b := TScopePanel.Create(FForm);
  box := TScopePanel.Create(FForm);
  lbl := TScopeLabel.Create(FForm);
  a.Parent := FForm;
  b.Parent := FForm;
  a.Controller := FA;
  b.Controller := FB;
  lbl.Parent := box;
  box.Parent := a;
  AssertSame(FA, lbl.ActiveController);
  box.Parent := b;
  AssertSame(FB, box.ActiveController);
  AssertSame(FB, lbl.ActiveController);
  lbl.Changes := 0;
  FA.Changed;
  AssertEquals('old source released', 0, lbl.Changes);
  FB.Changed;
  AssertTrue('new source subscribed', lbl.Changes > 0);
  box.Parent := nil;
  AssertSame('detached', TyDefaultController, lbl.ActiveController);
  box.Free;
  FB.Changed;
end;

procedure TParentControllerTest.TestExplicitChoiceAndReset;
var
  outer, inner: TScopePanel;
  lbl: TScopeLabel;
begin
  outer := TScopePanel.Create(FForm);
  inner := TScopePanel.Create(FForm);
  lbl := TScopeLabel.Create(FForm);
  outer.Parent := FForm;
  inner.Parent := outer;
  lbl.Parent := inner;
  outer.Controller := FA;
  AssertSame('set after parenting', FA, lbl.ActiveController);
  inner.Controller := FA;
  outer.Controller := FB;
  AssertSame('explicit even if it matched before', FA, lbl.ActiveController);
  inner.Controller := nil;
  AssertSame(FB, lbl.ActiveController);
  lbl.Controller := TyDefaultController;
  outer.Controller := FA;
  AssertSame('explicit global', TyDefaultController, lbl.ActiveController);
  lbl.Controller := nil;
  AssertSame(FA, lbl.ActiveController);
end;

procedure TParentControllerTest.TestFreedControllerRejoinsTheParent;
var
  a, b: TScopePanel;
  lbl: TScopeLabel;
begin
  a := TScopePanel.Create(FForm);
  b := TScopePanel.Create(FForm);
  lbl := TScopeLabel.Create(FForm);
  a.Parent := FForm;
  b.Parent := a;
  lbl.Parent := b;
  b.Controller := FB;
  lbl.Controller := FB;
  a.Controller := FA;
  FreeAndNil(FB);
  AssertNull('both local references are dropped', lbl.Controller);
  AssertNull(b.Controller);
  AssertSame(FA, b.ActiveController);
  AssertSame(FA, lbl.ActiveController);
  lbl.Changes := 0;
  FA.Changed;
  AssertTrue('inherited after freeing the explicit one', lbl.Changes > 0);
  FreeAndNil(FA);
  AssertSame(TyDefaultController, lbl.ActiveController);
  lbl.Changes := 0;
  TyDefaultController.Changed;
  AssertTrue('returned to the global listener list', lbl.Changes > 0);
end;

procedure TParentControllerTest.TestFrameAndFormScope;
var
  frame: TTyFrame;
  lbl: TScopeLabel;
begin
  frame := TTyFrame.Create(FForm);
  frame.Parent := FForm;
  lbl := TScopeLabel.Create(FForm);
  lbl.Parent := frame;
  FForm.Controller := FA;
  AssertSame(FA, TScopeFrame(frame).ActiveController);
  AssertSame(FA, lbl.ActiveController);
  frame.Controller := FB;
  AssertSame(FB, lbl.ActiveController);
  FForm.Controller := nil;
  AssertSame('frame wins', FB, lbl.ActiveController);
  frame.Controller := nil;
  AssertSame(TyDefaultController, lbl.ActiveController);
end;

procedure TParentControllerTest.TestFormChromeAndSurfaceReset;
var
  lbl: TScopeLabel;
  bar: TTyTitleBar;
begin
  bar := TTyTitleBar.Create(FForm);
  bar.Parent := FForm;
  FForm.TitleBar := bar;
  lbl := TScopeLabel.Create(FForm);
  lbl.Parent := bar;
  FForm.ApplyChromeTheme(FA);
  AssertSame(FA, lbl.ActiveController);
  FForm.Controller := nil;
  AssertSame('drops the propagated chrome theme', TyDefaultController, lbl.ActiveController);
  FForm.ApplyChromeTheme(FB);
  FreeAndNil(FB);
  AssertNull('direct ApplyChromeTheme also observes lifetime', FForm.Controller);
  AssertSame(TyDefaultController, lbl.ActiveController);
end;

procedure TParentControllerTest.TestEqualVersionStyleOverrides;
var
  panel: TScopePanel;
  lbl: TScopeLabel;
begin
  panel := TScopePanel.Create(FForm);
  panel.Parent := FForm;
  lbl := TScopeLabel.Create(FForm);
  lbl.Parent := panel;
  panel.StyleOverride := 'border-width: var(--edge);';
  lbl.StyleOverride := panel.StyleOverride;
  AssertEquals('setup', FA.Model.ThemeVersion, FB.Model.ThemeVersion);
  FForm.Controller := FA;
  AssertEquals(3, panel.CurrentStyle.BorderWidth);
  AssertEquals(3, lbl.CurrentStyle.BorderWidth);
  FForm.Controller := FB;
  AssertEquals(6, panel.CurrentStyle.BorderWidth);
  AssertEquals(6, lbl.CurrentStyle.BorderWidth);
end;

procedure TParentControllerTest.TestPlainContainerMovesBetweenThemes;
var
  a, b: TScopePanel;
  bridge: TPanel;
  lbl: TScopeLabel;
begin
  a := TScopePanel.Create(FForm);
  b := TScopePanel.Create(FForm);
  a.Parent := FForm;
  b.Parent := FForm;
  a.Controller := FA;
  b.Controller := FB;
  bridge := TPanel.Create(FForm);
  bridge.Parent := a;
  lbl := TScopeLabel.Create(FForm);
  lbl.Parent := bridge;
  bridge.Parent := b;
  AssertSame('the LCL panel moved without setting the label parent', FB, lbl.ActiveController);
  bridge.Parent := nil;
  AssertSame('the bridge is detached', TyDefaultController, lbl.ActiveController);
end;

procedure TParentControllerTest.TestNestedNativeContainersMoveWithoutTyMessages;
var
  a, b, inner: TScopePanel;
  left, right, bridge: TPanel;
  lbl: TScopeLabel;
  frame: TScopeFrame;
begin
  a := TScopePanel.Create(FForm);
  a.Parent := FForm;
  a.Controller := FA;
  b := TScopePanel.Create(FForm);
  b.Parent := FForm;
  b.Controller := FB;
  left := TPanel.Create(FForm);
  left.Parent := a;
  right := TPanel.Create(FForm);
  right.Parent := b;
  bridge := TPanel.Create(FForm);
  bridge.Parent := left;
  inner := TScopePanel.Create(FForm);
  inner.Parent := a;
  lbl := TScopeLabel.Create(FForm);
  lbl.Parent := inner;
  { Adding a native bridge keeps FA, but must arm the grandchild for a
    subsequent move that neither Ty host can see. }
  inner.Parent := bridge;
  frame := TScopeFrame(TTyFrame.Create(FForm));
  frame.Parent := bridge;
  AssertSame('initial branch', FA, lbl.ActiveController);
  bridge.Parent := right;
  AssertSame('first read can be a grandchild', FB, lbl.ActiveController);
  AssertSame('windowed control', FB, inner.ActiveController);
  AssertSame('frame', FB, frame.ActiveController);
  lbl.Changes := 0;
  FA.Changed;
  AssertEquals('old subscription dropped', 0, lbl.Changes);
  FB.Changed;
  AssertTrue('new subscription installed', lbl.Changes > 0);
  bridge.Parent := nil;
  AssertSame('detached native subtree', TyDefaultController, inner.ActiveController);
  AssertSame('detached frame', TyDefaultController, frame.ActiveController);
end;

procedure TParentControllerTest.TestNativeParentDestroyedBeforeChild;
var
  scope: TScopePanel;
  bridge: TPanel;
  lbl: TScopeLabel;
begin
  scope := TScopePanel.Create(FForm);
  scope.Parent := FForm;
  scope.Controller := FA;
  bridge := TPanel.Create(FForm);
  bridge.Parent := scope;
  lbl := TScopeLabel.Create(FForm);
  lbl.Parent := bridge;
  AssertSame('before native parent destruction', FA, lbl.ActiveController);
  bridge.Free;
  AssertNull('LCL detached child', lbl.Parent);
  AssertSame('survived parent destruction', TyDefaultController, lbl.ActiveController);
  lbl.Changes := 0;
  FA.Changed;
  AssertEquals('detached listener', 0, lbl.Changes);
end;

procedure TParentControllerTest.TestNativeMoveDuringThemeBroadcast;
var
  source, dest, outer, child: TScopePanel;
  left, right, bridge: TPanel;
begin
  source := TScopePanel.Create(FForm);
  source.Parent := FForm;
  source.Controller := FA;
  dest := TScopePanel.Create(FForm);
  dest.Parent := FForm;
  dest.Controller := FB;
  left := TPanel.Create(FForm);
  left.Parent := source;
  right := TPanel.Create(FForm);
  right.Parent := dest;
  bridge := TPanel.Create(FForm);
  bridge.Parent := left;
  { Subscribe the child before its eventual parent. Invalidate on the old
    theme may discover the move and unsubscribe both controls at once. }
  child := TScopePanel.Create(FForm);
  child.Parent := bridge;
  outer := TScopePanel.Create(FForm);
  outer.Parent := bridge;
  child.Parent := outer;
  bridge.Parent := right;
  outer.ReadThemeOnInvalidate := True;
  source.Changes := 0;
  FA.Changed;
  AssertTrue('earlier listener still reached', source.Changes > 0);
  AssertSame(FB, child.ActiveController);
  AssertSame(FB, outer.ActiveController);
end;

procedure TParentControllerTest.TestCachedGridMenuFollowsGrid;
var
  panel: TScopePanel;
  grid: TScopeGrid;
  menu: TTyPopupMenu;
begin
  panel := TScopePanel.Create(FForm);
  panel.Parent := FForm;
  panel.Controller := FA;
  grid := TScopeGrid.Create(FForm);
  grid.Parent := panel;
  grid.ColCount := 2;
  menu := TTyPopupMenu(grid.HeaderMenuFor(0));
  AssertSame('opened under A', FA, menu.Controller);
  panel.Controller := FB;
  AssertSame('reused popup', menu, grid.HeaderMenuFor(0));
  AssertSame('reopened under B', FB, menu.Controller);
  grid.Controller := FA;
  grid.HeaderMenuFor(0);
  FreeAndNil(FA);
  AssertSame('after removing the explicit controller', FB,
    TTyPopupMenu(grid.HeaderMenuFor(0)).Controller);
end;

procedure TParentControllerTest.TestParentCanGoBeforeItsChild;
var
  panel: TScopePanel;
  lbl: TScopeLabel;
begin
  panel := TScopePanel.Create(FForm);
  panel.Parent := FForm;
  panel.Controller := FA;
  lbl := TScopeLabel.Create(FForm);
  lbl.Parent := panel;
  panel.Free;
  AssertNull(lbl.Parent);
  AssertSame(TyDefaultController, lbl.ActiveController);
  lbl.Changes := 0;
  FA.Changed;
  AssertEquals('orphan is no longer listening', 0, lbl.Changes);
end;

procedure TParentControllerTest.TestInheritedControllerIsNotStreamed;
var
  panel: TTyPanel;
  text: TStringStream;
begin
  FA.Name := 'LocalTheme';
  FForm.Controller := FA;
  panel := TTyPanel.Create(FForm);
  panel.Name := 'Box';
  panel.Parent := FForm;
  text := TStringStream.Create('');
  try
    WriteComponentAsTextToStream(text, panel);
    AssertEquals('inherited binding is transient', 0, Pos('Controller =', text.DataString));
    panel.Controller := FA;
    text.Size := 0;
    text.Position := 0;
    WriteComponentAsTextToStream(text, panel);
    AssertTrue('an explicit match is still stored',
      Pos('Controller = LocalTheme', text.DataString) > 0);
  finally
    text.Free;
  end;
end;

procedure TParentControllerTest.TestEmbeddedFormFollowsItsHost;
var
  embedded: TTyForm;
  panel: TScopePanel;
begin
  embedded := TTyForm.CreateNew(nil);
  try
    embedded.Parent := FForm;
    panel := TScopePanel.Create(embedded);
    panel.Parent := embedded;
    FForm.Controller := FA;
    AssertSame(FA, panel.ActiveController);
    AssertEquals('embedded background', FForm.Color, embedded.Color);
    embedded.Controller := FB;
    AssertSame(FB, panel.ActiveController);
    AssertTrue('own background', FForm.Color <> embedded.Color);
    embedded.Controller := nil;
    AssertEquals('back to host', FForm.Color, embedded.Color);
    FreeAndNil(FA);
    AssertSame('host lost its controller', TyDefaultController, panel.ActiveController);
  finally
    embedded.Free;
  end;
end;

procedure TParentControllerTest.TestDetachedPopupContent;
var
  popup: TTyDropdownPopup;
  lbl: TScopeLabel;
begin
  popup := TTyDropdownPopup.Create;
  lbl := TScopeLabel.Create(FForm);
  try
    popup.Controller := FA;
    popup.SetContent(lbl);
    AssertSame('on the helper form', FA, lbl.ActiveController);
    popup.Controller := FB;
    AssertSame('a reused popup', FB, lbl.ActiveController);
    FreeAndNil(FB);
    AssertNull('the popup must not use a freed controller on resize', popup.Controller);
    AssertSame(TyDefaultController, lbl.ActiveController);
    popup.Controller := FA;
  finally
    popup.Free;
  end;
  AssertNull('the owner keeps its content', lbl.Parent);
  AssertSame(TyDefaultController, lbl.ActiveController);
end;

{ #543: a control that keeps its own copy of the StyleOverride cache must drop it when
  the theme it inherits moves to another controller whose model has the same version. }
procedure TParentControllerTest.TestAlertOverrideFollowsEqualVersionSwitch;
var
  host: TScopePanel;
  alert: TScopeAlert;
begin
  host := TScopePanel.Create(FForm);
  host.Parent := FForm;
  host.Controller := FA;
  alert := TScopeAlert(TTyAlert.Create(FForm));
  alert.Parent := host;
  alert.StyleOverride := 'background: var(--probe);';
  AssertEquals('setup', FA.Model.ThemeVersion, FB.Model.ThemeVersion);
  AssertEquals('under A', $FF0000, alert.AlertStyle.Background.Color and $FFFFFF);
  host.Controller := FB;
  AssertEquals('under B', $00FF00, alert.AlertStyle.Background.Color and $FFFFFF);
end;

procedure TParentControllerTest.TestEmbeddedFormOverrideFollowsEqualVersionSwitch;
var
  embedded: TTyForm;
  colA: TColor;
begin
  embedded := TTyForm.CreateNew(nil);
  try
    embedded.StyleOverride := 'background: var(--probe);';
    embedded.Parent := FForm;
    AssertEquals('setup', FA.Model.ThemeVersion, FB.Model.ThemeVersion);
    FForm.Controller := FA;
    colA := embedded.Color;
    AssertEquals('under A', Integer(TColor($0000FF)), Integer(colA));
    FForm.Controller := FB;
    AssertEquals('under B', Integer(TColor($00FF00)), Integer(embedded.Color));
  finally
    embedded.Free;
  end;
end;

{ #543: the StyleClass and StyleOverride editors read the theme the control is drawn with,
  not only its own Controller property. }
procedure TParentControllerTest.TestEffectiveControllerForTheEditors;
var
  panel: TScopePanel;
  lbl: TScopeLabel;
  frame: TTyFrame;
  bridge: TPanel;
  embedded: TTyForm;
begin
  panel := TScopePanel.Create(FForm);
  panel.Parent := FForm;
  panel.Controller := FA;
  lbl := TScopeLabel.Create(FForm);
  lbl.Parent := panel;
  frame := TTyFrame.Create(FForm);
  frame.Parent := panel;
  bridge := TPanel.Create(FForm);
  bridge.Parent := panel;
  AssertSame('windowed, own', FA, TyEffectiveController(panel));
  AssertSame('graphic, inherited', FA, TyEffectiveController(lbl));
  AssertSame('frame, inherited', FA, TyEffectiveController(frame));
  AssertSame('a plain LCL control', FA, TyEffectiveController(bridge));
  lbl.Controller := FB;
  AssertSame('own wins', FB, TyEffectiveController(lbl));
  AssertSame('top-level form without one', TyDefaultController, TyEffectiveController(FForm));
  FForm.Controller := FB;
  AssertSame('form, own', FB, TyEffectiveController(FForm));
  embedded := TTyForm.CreateNew(nil);
  try
    embedded.Parent := panel;
    AssertSame('embedded form, from its host', FA, TyEffectiveController(embedded));
  finally
    embedded.Free;
  end;
  AssertNull('not a control', TyEffectiveController(FA));
  AssertNull('nil', TyEffectiveController(nil));
end;

{ #543: a TTyPopupMenu without a Controller of its own themes like the control it pops up
  from; its own Controller still wins. }
procedure TParentControllerTest.TestPopupMenuFollowsItsPopupComponent;
var
  panel: TScopePanel;
  lbl: TScopeLabel;
  bridge: TPanel;
  menu: TTyPopupMenu;
begin
  panel := TScopePanel.Create(FForm);
  panel.Parent := FForm;
  panel.Controller := FA;
  lbl := TScopeLabel.Create(FForm);
  lbl.Parent := panel;
  bridge := TPanel.Create(FForm);
  bridge.Parent := panel;
  menu := TTyPopupMenu.Create(FForm);
  menu.Items.Add(TMenuItem.Create(menu));
  menu.Items[0].Caption := 'One';
  menu.PopupComponent := lbl;
  AssertSame('from a Ty control', FA, TScopeView(menu.RendererForTest.ViewForTest).ActiveController);
  menu.PopupComponent := bridge;
  panel.Controller := FB;
  AssertSame('from a plain control, re-read on each pop-up', FB,
    TScopeView(menu.RendererForTest.ViewForTest).ActiveController);
  menu.Controller := FA;
  AssertSame('its own Controller wins', FA, TScopeView(menu.RendererForTest.ViewForTest).ActiveController);
  menu.Controller := nil;
  menu.PopupComponent := nil;
  AssertSame('nothing to follow', TyDefaultController,
    TScopeView(menu.RendererForTest.ViewForTest).ActiveController);
end;

{ #543 item 4: the inherited controller is cached for controls under a plain LCL container.
  Each test below is one way the answer can change; the cache must see every one of them, and
  through the style reads too, not only ActiveController. }
procedure TParentControllerTest.TestNativeMoveAboveTheBridgeIsSeen;
var
  a, b: TScopePanel;
  pa, pb, outer, mid, inner: TPanel;
  lbl: TScopeLabel;
  box: TScopePanel;
begin
  { Moves between two plain panels: no Ty host hears of them (a Ty host that receives a
    plain container does, through CM_CONTROLCHANGE). }
  a := TScopePanel.Create(FForm);
  a.Parent := FForm;
  a.Controller := FA;
  b := TScopePanel.Create(FForm);
  b.Parent := FForm;
  b.Controller := FB;
  pa := TPanel.Create(FForm);
  pa.Parent := a;
  pb := TPanel.Create(FForm);
  pb.Parent := b;
  outer := TPanel.Create(FForm);
  outer.Parent := pa;
  mid := TPanel.Create(FForm);
  mid.Parent := outer;
  inner := TPanel.Create(FForm);
  inner.Parent := mid;
  lbl := TScopeLabel.Create(FForm);
  lbl.Parent := inner;
  box := TScopePanel.Create(FForm);
  box.Parent := inner;
  lbl.StyleOverride := 'border-width: var(--edge);';
  box.StyleOverride := lbl.StyleOverride;
  AssertEquals('graphic, under A', 3, lbl.CurrentStyle.BorderWidth);
  AssertEquals('windowed, under A', 3, box.CurrentStyle.BorderWidth);
  AssertSame(FA, lbl.ActiveController);
  { the top of three plain panels moves: nothing Ty is told }
  outer.Parent := pb;
  AssertEquals('graphic, three levels down', 6, lbl.CurrentStyle.BorderWidth);
  AssertEquals('windowed, three levels down', 6, box.CurrentStyle.BorderWidth);
  { the middle one moves back under A, past the top }
  mid.Parent := pa;
  AssertSame('a middle panel moved', FA, lbl.ActiveController);
  AssertSame(FA, box.ActiveController);
  { a plain container is put between the label and its parent: same theme, new chain }
  outer.Parent := pa;
  inner.Parent := outer;
  AssertSame('same answer through a new chain', FA, lbl.ActiveController);
  outer.Parent := pb;
  AssertSame('and that chain is the one watched', FB, lbl.ActiveController);
  AssertSame(FB, box.ActiveController);
end;

procedure TParentControllerTest.TestHostInsideANativeChainChangesItsController;
var
  a, host: TScopePanel;
  top, bridge: TPanel;
  lbl: TScopeLabel;
begin
  a := TScopePanel.Create(FForm);
  a.Parent := FForm;
  a.Controller := FA;
  top := TPanel.Create(FForm);
  top.Parent := a;
  host := TScopePanel.Create(FForm);
  host.Parent := top;
  bridge := TPanel.Create(FForm);
  bridge.Parent := host;
  lbl := TScopeLabel.Create(FForm);
  lbl.Parent := bridge;
  AssertSame('through two plain panels', FA, lbl.ActiveController);
  host.Controller := FB;
  AssertSame('the host between them set one', FB, lbl.ActiveController);
  host.Controller := nil;
  AssertSame('and cleared it', FA, lbl.ActiveController);
  a.Controller := FB;
  AssertSame('the outer host changed', FB, lbl.ActiveController);
  FForm.Controller := FA;
  a.Controller := nil;
  AssertSame('up to the form', FA, lbl.ActiveController);
end;

procedure TParentControllerTest.TestControllerFreedUnderANativeChain;
var
  a: TScopePanel;
  bridge: TPanel;
  lbl: TScopeLabel;
begin
  FForm.Controller := FB;
  a := TScopePanel.Create(FForm);
  a.Parent := FForm;
  a.Controller := FA;
  bridge := TPanel.Create(FForm);
  bridge.Parent := a;
  lbl := TScopeLabel.Create(FForm);
  lbl.Parent := bridge;
  lbl.StyleOverride := 'border-width: var(--edge);';
  AssertEquals(3, lbl.CurrentStyle.BorderWidth);
  FreeAndNil(FA);
  AssertSame('falls back to the form', FB, lbl.ActiveController);
  AssertEquals('and reads it', 6, lbl.CurrentStyle.BorderWidth);
  FreeAndNil(FB);
  AssertSame(TyDefaultController, lbl.ActiveController);
end;

procedure TParentControllerTest.TestNativeRootAttachedLater;
var
  a: TScopePanel;
  pa, root, bridge: TPanel;
  lbl: TScopeLabel;
begin
  a := TScopePanel.Create(FForm);
  a.Parent := FForm;
  a.Controller := FA;
  pa := TPanel.Create(FForm);
  pa.Parent := a;
  root := TPanel.Create(FForm);
  bridge := TPanel.Create(FForm);
  bridge.Parent := root;
  lbl := TScopeLabel.Create(FForm);
  lbl.Parent := bridge;
  AssertSame('a detached plain tree', TyDefaultController, lbl.ActiveController);
  root.Parent := pa;
  AssertSame('attached under A', FA, lbl.ActiveController);
  root.Parent := nil;
  AssertSame('detached again', TyDefaultController, lbl.ActiveController);
  root.Free;
end;

{ ---------------------------------------------------------------------------------------
  #543 review round. A resolve with no cache at all: the oracle for the cache. }
type
  TRvCC = class(TTyCustomControl);
  TRvGC = class(TTyGraphicControl);

function RvBrute(C: TControl): TTyCustomStyleController;
var
  p: TWinControl;
  host: ITyControllerHost;
  r: TTyCustomStyleController;
begin
  if C is TTyCustomControl then r := TRvCC(C).Controller else r := TRvGC(C).Controller;
  if (r <> nil) and not (csDestroying in r.ComponentState) then Exit(r);
  p := C.Parent;
  while (p <> nil) and not (csDestroying in p.ComponentState) do
  begin
    r := nil;
    if p is TTyCustomControl then r := TRvCC(p).Controller
    else if Supports(p, ITyControllerHost, host) then r := host.LocalController;
    if (r <> nil) and not (csDestroying in r.ComponentState) then Exit(r);
    p := p.Parent;
  end;
  Result := TyDefaultController;
end;

function RvActive(C: TControl): TTyCustomStyleController;
begin
  if C is TTyCustomControl then Result := TRvCC(C).ActiveController
  else Result := TRvGC(C).ActiveController;
end;

{ reviewer: a native subtree taken out, the host above its old place changes theme, the
  subtree goes back to the same native parent. No message reaches the label. }
procedure TParentControllerTest.RvDetachReattachAcrossAControllerChange;
var
  host: TScopePanel;
  g, p: TPanel;
  lbl: TScopeLabel;
begin
  host := TScopePanel.Create(FForm);
  host.Parent := FForm;
  host.Controller := FA;
  g := TPanel.Create(FForm);
  g.Parent := host;
  p := TPanel.Create(FForm);
  p.Parent := g;
  lbl := TScopeLabel.Create(FForm);
  lbl.Parent := p;
  AssertSame('setup', FA, lbl.ActiveController);
  p.Parent := nil;
  host.Controller := FB;
  p.Parent := g;
  AssertSame('fresh resolution', FB, RvBrute(lbl));
  AssertSame('cached answer after detach / theme change / reattach', FB, lbl.ActiveController);
end;

{ reviewer: a host and the plain panel in it are freed while a plain subtree is out; new ones
  of the same classes take their memory; the subtree is put into the new plain panel. }
procedure TParentControllerTest.RvAddressReuse;
var
  host, host2: TScopePanel;
  g, g2, p: TPanel;
  lbl: TScopeLabel;
  hostAddr, gAddr: Pointer;
  spare: TList;
  i: Integer;
begin
  host := TScopePanel.Create(nil);
  host.Parent := FForm;
  host.Controller := FA;
  g := TPanel.Create(nil);
  g.Parent := host;
  p := TPanel.Create(FForm);
  p.Parent := g;
  lbl := TScopeLabel.Create(FForm);
  lbl.Parent := p;
  AssertSame('setup', FA, lbl.ActiveController);
  hostAddr := host; gAddr := g;
  p.Parent := nil;
  g.Free;
  host.Free;
  spare := TList.Create;
  host2 := TScopePanel.Create(nil);
  while (Pointer(host2) <> hostAddr) and (spare.Count < 200) do
  begin
    spare.Add(host2);
    host2 := TScopePanel.Create(nil);
  end;
  host2.Controller := FB;
  host2.Parent := FForm;
  g2 := TPanel.Create(nil);
  while (Pointer(g2) <> gAddr) and (spare.Count < 400) do
  begin
    spare.Add(g2);
    g2 := TPanel.Create(nil);
  end;
  for i := 0 to spare.Count - 1 do TObject(spare[i]).Free;
  spare.Free;
  g2.Parent := host2;
  p.Parent := g2;
  try
    AssertTrue(Format('memory reused: host %s g %s', [BoolToStr(Pointer(host2) = hostAddr, True),
      BoolToStr(Pointer(g2) = gAddr, True)]), (Pointer(host2) = hostAddr) and (Pointer(g2) = gAddr));
    AssertSame('fresh resolution', FB, RvBrute(lbl));
    AssertSame('cached answer through reused addresses', FB, lbl.ActiveController);
  finally
    p.Parent := nil;
    g2.Free;
    host2.Free;
  end;
end;

{ Random trees against the uncached resolve (RvBrute). Reads come only now and then, so a stale
  answer has time to survive: plain subtrees and Ty subtrees go out and back into the same
  parent while the hosts above their old place change theme, controllers and containers are
  freed and made again at once (often at the same address), and a leaf is read only by chance.
  AMism counts reads where the cached answer and the fresh one differ. }
procedure RunFuzz(AForm: TTyForm; ASeed: Cardinal; AOps: Integer; out AMism, AReads: Integer;
  out AMsg: string);
var
  conts, leaves, own, ctls, stashC, stashP, anc: TList;
  f2: TForm;
  op, i, excs: Integer;
  c, target: TWinControl;
  l: TControl;
  isTy: Boolean;

  function RndCtl: TTyStyleController;
  begin
    if Random(4) = 0 then Result := nil else Result := TTyStyleController(ctls[Random(ctls.Count)]);
  end;

  function IsUnder(AChild, AAnc: TWinControl): Boolean;
  begin
    while AChild <> nil do
    begin
      if AChild = AAnc then Exit(True);
      AChild := AChild.Parent;
    end;
    Result := False;
  end;

  function RndParent(AFor: TControl): TWinControl;
  begin
    Result := nil;
    if Random(8) = 0 then Exit;
    Result := TWinControl(conts[Random(conts.Count)]);
    if (AFor is TWinControl) and IsUnder(Result, TWinControl(AFor)) then Result := nil;
  end;

  procedure ReadOne;
  var cc: TControl; want, got: TTyCustomStyleController;
  begin
    if leaves.Count = 0 then Exit;
    cc := TControl(leaves[Random(leaves.Count)]);
    Inc(AReads);
    want := RvBrute(cc);
    got := RvActive(cc);
    if want <> got then
    begin
      Inc(AMism);
      if AMsg = '' then
        AMsg := Format('op %d: %s fresh %p cached %p', [op, cc.ClassName, Pointer(want), Pointer(got)]);
    end;
  end;

  function NewCtl(ATag: Integer): TTyStyleController;
  begin
    { no theme loaded: the answers are compared by identity, and loading one costs far more
      than the whole tree }
    Result := TTyStyleController.Create(nil);
    Result.Tag := ATag;
  end;

  procedure Forget(AOld: TWinControl);
  var k: Integer;
  begin
    conts.Remove(AOld); leaves.Remove(AOld); own.Remove(AOld);
    for k := stashC.Count - 1 downto 0 do
      if stashC[k] = Pointer(AOld) then
      begin
        stashC.Delete(k); stashP.Delete(k);
      end
      else if stashP[k] = Pointer(AOld) then
        stashP[k] := nil;
  end;

  function NewContainer(ATy: Boolean): TWinControl;
  begin
    if ATy then
    begin
      Result := TTyPanel.Create(nil);
      if Random(2) = 0 then TTyPanel(Result).Controller := RndCtl;
      leaves.Add(Result);
    end
    else Result := TPanel.Create(nil);
    own.Add(Result); conts.Add(Result);
  end;

begin
  RandSeed := ASeed;
  AMism := 0; AReads := 0; AMsg := ''; excs := 0;
  conts := TList.Create; leaves := TList.Create; own := TList.Create; ctls := TList.Create;
  stashC := TList.Create; stashP := TList.Create; anc := TList.Create;
  f2 := TForm.CreateNew(nil);
  try
    for i := 0 to 2 do ctls.Add(NewCtl(i * 40 + 10));
    conts.Add(AForm); conts.Add(f2);
    for i := 0 to 11 do
    begin
      c := NewContainer(i mod 3 = 0);
      c.Parent := RndParent(c);
    end;
    for i := 0 to 9 do
    begin
      l := TTyLabel.Create(nil);
      own.Add(l); leaves.Add(l);
      l.Parent := RndParent(nil);
    end;
    for op := 1 to AOps do
    begin
      try
        case Random(24) of
          0, 1:   { move anything }
            begin
              l := TControl(own[Random(own.Count)]);
              l.Parent := RndParent(l);
            end;
          2..5:   { take a container out, remembering where it was }
            if stashC.Count < 6 then
            begin
              l := TControl(own[Random(own.Count)]);
              if (l is TWinControl) and (l.Parent <> nil) and (stashC.IndexOf(l) < 0) then
              begin
                stashC.Add(l); stashP.Add(l.Parent);
                l.Parent := nil;
              end;
            end;
          6..9:   { put one back where it was }
            if stashC.Count > 0 then
            begin
              i := Random(stashC.Count);
              c := TWinControl(stashC[i]); target := TWinControl(stashP[i]);
              stashC.Delete(i); stashP.Delete(i);
              if (target <> nil) and (c.Parent = nil) and not IsUnder(target, c) then
                c.Parent := target;
            end;
          10..12: { a host changes its theme, attached or not }
            begin
              l := TControl(conts[Random(conts.Count)]);
              if l is TTyPanel then TTyPanel(l).Controller := RndCtl
              else if l = AForm then AForm.Controller := RndCtl;
            end;
          13:     { a controller freed and made again at once (rarely: making one is slow) }
            if Random(40) = 0 then
            begin
              i := Random(ctls.Count);
              TObject(ctls[i]).Free;
              ctls[i] := NewCtl(op);
            end;
          14:     { a container freed and made again at once, same class, same parent; a
                    subtree waiting to go back into the old one goes into the new one }
            begin
              l := TControl(own[Random(own.Count)]);
              if l is TWinControl then
              begin
                target := l.Parent;
                isTy := l is TTyPanel;
                Forget(TWinControl(l));
                l.Free;
                c := NewContainer(isTy);
                for i := 0 to stashP.Count - 1 do
                  if stashP[i] = nil then stashP[i] := c;
                if (target <> nil) and (conts.IndexOf(target) >= 0) then c.Parent := target;
              end;
            end;
          15:     { a control's own theme }
            begin
              l := TControl(leaves[Random(leaves.Count)]);
              if l is TTyCustomControl then TRvCC(l).Controller := RndCtl
              else TRvGC(l).Controller := RndCtl;
            end;
          16:     { a whole plain form put into the tree and taken out }
            if f2.Parent = nil then f2.Parent := RndParent(f2) else f2.Parent := nil;
          20..23: { a subtree goes out, a host above its old place changes theme, and the
                    subtree goes back to the same parent }
            begin
              l := TControl(leaves[Random(leaves.Count)]);
              anc.Clear;
              c := l.Parent;
              while c <> nil do
              begin
                anc.Add(c);
                c := c.Parent;
              end;
              if anc.Count >= 2 then
              begin
                i := Random(anc.Count - 1);
                c := TWinControl(anc[i]);
                target := c.Parent;
                if (c <> AForm) then
                begin
                  c.Parent := nil;
                  l := TControl(anc[i + 1 + Random(anc.Count - i - 1)]);
                  if l is TTyPanel then TTyPanel(l).Controller := RndCtl
                  else if l = AForm then AForm.Controller := RndCtl;
                  c.Parent := target;
                end;
              end;
            end;
          17..19: ReadOne;
        end;
      except
        on E: Exception do
        begin
          Inc(excs);
          if AMsg = '' then AMsg := Format('op %d raised %s', [op, E.Message]);
        end;
      end;
      if Random(8) = 0 then ReadOne;
    end;
    for i := 0 to leaves.Count - 1 do ReadOne;
    Inc(AMism, excs);
  finally
    f2.Parent := nil;
    for i := own.Count - 1 downto 0 do TControl(own[i]).Parent := nil;
    for i := own.Count - 1 downto 0 do TObject(own[i]).Free;
    f2.Free;
    AForm.Controller := nil;
    for i := 0 to ctls.Count - 1 do TObject(ctls[i]).Free;
    conts.Free; leaves.Free; own.Free; ctls.Free; stashC.Free; stashP.Free; anc.Free;
  end;
end;

{ #543: random trees against the uncached resolve (see RunFuzz). Fixed seeds, so a failure
  repeats; before the controller generation, seeds 1, 2, 3 and 543 found stale answers. }
procedure TParentControllerTest.TestRandomTreesMatchAFreshResolve;
const
  Seeds: array[0..5] of Cardinal = (1, 2, 3, 543, 20261214, 4242);
var
  i, mism, reads: Integer;
  msg: string;
begin
  for i := 0 to High(Seeds) do
  begin
    RunFuzz(FForm, Seeds[i], 3000, mism, reads, msg);
    AssertEquals(Format('seed %d, %d reads: %s', [Seeds[i], reads, msg]), 0, mism);
  end;
end;

{ #543 review: a popup menu shown from code, with no PopupComponent, takes its owner's theme,
  as ResolveRightToLeft takes its owner's direction. }
procedure TParentControllerTest.TestPopupMenuFallsBackToItsOwner;
var
  panel: TScopePanel;
  menu: TTyPopupMenu;
begin
  panel := TScopePanel.Create(FForm);
  panel.Parent := FForm;
  panel.Controller := FA;
  menu := TTyPopupMenu.Create(panel);
  menu.Items.Add(TMenuItem.Create(menu));
  AssertSame('owned by a themed panel', FA,
    TScopeView(menu.RendererForTest.ViewForTest).ActiveController);
  menu := TTyPopupMenu.Create(FForm);
  menu.Items.Add(TMenuItem.Create(menu));
  FForm.Controller := FB;
  AssertSame('owned by a themed form', FB,
    TScopeView(menu.RendererForTest.ViewForTest).ActiveController);
end;

{ #543 review: the pop-up keeps a controller it borrowed from its control; when that one is
  freed while the menu is open, the next submenu must not be handed the freed object. }
procedure TParentControllerTest.TestBorrowedControllerFreedWhileTheMenuIsOpen;
var
  panel: TScopePanel;
  lbl: TScopeLabel;
  menu: TTyPopupMenu;
  sub: TMenuItem;
  ctl: TTyStyleController;
  r: TTyMenuPopup;
begin
  ctl := TTyStyleController.Create(nil);
  panel := TScopePanel.Create(FForm);
  panel.Parent := FForm;
  panel.Controller := ctl;
  lbl := TScopeLabel.Create(FForm);
  lbl.Parent := panel;
  menu := TTyPopupMenu.Create(FForm);
  sub := TMenuItem.Create(menu);
  sub.Caption := 'More';
  menu.Items.Add(sub);
  sub.Add(TMenuItem.Create(menu));
  sub.Items[0].Caption := 'Inner';
  menu.PopupComponent := lbl;
  r := menu.RendererForTest;
  AssertSame('borrowed', ctl, TScopeView(r.ViewForTest).ActiveController);
  BeginPoison;
  try
    ctl.Free;
    AssertNull('the pop-up let go of it', r.Controller);
    r.ActivateRowForTest(0);   { opens the submenu: its view gets the pop-up's controller }
  finally
    EndPoison;
  end;
end;

{ #543 review: LCL never clears PopupComponent; the control it names can be gone by the time
  the menu is shown again from code. }
procedure TParentControllerTest.TestPopupComponentFreedBeforeTheNextPopup;
var
  panel: TScopePanel;
  lbl: TScopeLabel;
  menu: TTyPopupMenu;
begin
  panel := TScopePanel.Create(FForm);
  panel.Parent := FForm;
  panel.Controller := FA;
  lbl := TScopeLabel.Create(nil);
  lbl.Parent := panel;
  menu := TTyPopupMenu.Create(FForm);
  menu.Items.Add(TMenuItem.Create(menu));
  menu.PopupComponent := lbl;
  AssertSame('from the label', FA, TScopeView(menu.RendererForTest.ViewForTest).ActiveController);
  FForm.Controller := FB;
  BeginPoison;
  try
    lbl.Free;
    AssertNull('forgotten', menu.PopupComponent);
    AssertSame('from the owner now', FB,
      TScopeView(menu.RendererForTest.ViewForTest).ActiveController);
  finally
    EndPoison;
  end;
end;

initialization
  RegisterTest(TParentControllerTest);
end.
