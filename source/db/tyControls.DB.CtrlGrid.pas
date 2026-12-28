unit tyControls.DB.CtrlGrid;
{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Controls, Graphics, DB, LMessages, Forms,
  tyControls.Base, tyControls.Controller, tyControls.ScrollBar;

type
  TTyDBCtrlGridOrientation = (cgoVertical, cgoHorizontal);
  TTyDBCtrlGridBorder = (cgbNone, cgbSingle);
  { What a key does in the grid (VCL's TDBCtrlGridKey): DoKey runs one. }
  TTyDBCtrlGridKey = (cgkNull, cgkEditMode, cgkPriorTab, cgkNextTab, cgkLeft, cgkRight, cgkUp,
    cgkDown, cgkScrollUp, cgkScrollDown, cgkPageUp, cgkPageDown, cgkHome, cgkEnd, cgkInsert,
    cgkAppend, cgkDelete, cgkCancel);
  TTyDBCtrlGridPaintPanelEvent = procedure(Sender: TObject; ACanvas: TCanvas;
    AIndex: Integer; const ARect: TRect; ASelected: Boolean) of object;

  TTyCustomDBCtrlGrid = class(TTyCustomControl)
  private
    FPanel: TWinControl;
    FScrollBar: TTyScrollBar;
    FDataLink: TDataLink;
    FOrientation: TTyDBCtrlGridOrientation;
    FPanelBorder: TTyDBCtrlGridBorder;
    FRowCount, FColCount, FPanelWidth, FPanelHeight: Integer;
    FVisibleRows, FVisibleCols, FCellWidth, FCellHeight: Integer;
    FAllowInsert, FAllowDelete: Boolean;
    FUpdatingLayout, FUpdatingBar, FPaintingPanels: Boolean;
    FOnPaintPanel: TTyDBCtrlGridPaintPanelEvent;
    { The replicas the other panels are painted with, one per panel index (#532): built once,
      their data read again only when the record in that panel changed, all of them built again
      when ReplicaKey (the template, the layout, the theme) changes. }
    FReplicas: TFPList;
    FReplicaSource: TDataSource;
    FReplicaKey: string;
    FLastCurrent: Integer;
    { #788: the record that was pressed has another panel now. }
    FPanelsSlid: Boolean;
    FBarPosition: Integer;    { where the bar was put }
    { The replicas are to be built again. Set where freeing them is not safe -- inside a
      dataset event, whose loop over the dataset's data sources must not see one go -- and
      acted on at the next paint. }
    FReplicasStale: Boolean;
    function GetDataSource: TDataSource;
    procedure SetDataSource(AValue: TDataSource);
    function GetPanelCount: Integer;
    function GetPanelIndex: Integer;
    procedure SetPanelIndex(AValue: Integer);
    procedure SetRowCount(AValue: Integer);
    procedure SetColCount(AValue: Integer);
    procedure SetPanelWidth(AValue: Integer);
    procedure SetPanelHeight(AValue: Integer);
    procedure SetOrientation(AValue: TTyDBCtrlGridOrientation);
    procedure SetPanelBorder(AValue: TTyDBCtrlGridBorder);
    function GetSelectedColor: TColor;
    procedure SetSelectedColor(AValue: TColor);
    function PanelAt(X, Y: Integer): Integer;
    procedure ResizeToPanels;
    procedure UpdateLayout;
    procedure UpdatePanels;
    procedure UpdateScrollBar;
    procedure ScrollBarChanged(Sender: TObject);
    procedure UpdateChildSources(AControl: TControl; AOld, ANew: TDataSource);
    { The template's controls: the grid's own children in the designer, the live panel's at
      run time. IsInternal: the panel and the scroll bar, which are never part of it. }
    function ItemControls: TWinControl;
    function IsInternal(AControl: TControl): Boolean;
    procedure UpdateItemSources(AOld, ANew: TDataSource);
    procedure MoveInternalsLast;
    procedure FreeReplicas(AWithSource: Boolean = False);
    function CellExtent(AViewWidth, AViewHeight: Integer): TPoint;
    function TemplateControlUsesKey(AControl: TControl; AKey: Word): Boolean;
    procedure HatchDesignPanel(const ARect: TRect);
    procedure MarkReplicasDirty;
    procedure MarkReplicaDirty(AIndex: Integer);
    function ReplicaFor(AIndex: Integer): TObject;
    function ReplicaKey: string;
    function HasTemplateControls: Boolean;
    function GetEditMode: Boolean;
    procedure SetEditMode(AValue: Boolean);
    function IsTemplateControl(AControl: TControl): Boolean;
    function FirstTemplateControl: TWinControl;
    function FindNextTemplate(AStart: TWinControl; AForward: Boolean;
      out AWrap: Integer): TWinControl;
    procedure SelectNextTemplate(AForward: Boolean);
    procedure ScrollRecord(AInc: Integer);
    { To the record that many panels on. }
    procedure MoveBy(APanels: Integer);
    procedure AppKeyDownBefore(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure CMGetDataLink(var Message: TLMessage); message CM_GETDATALINK;
    procedure CMControlListChange(var Message: TLMessage); message CM_CONTROLLISTCHANGE;
    procedure CMControlChange(var Message: TLMessage); message CM_CONTROLCHANGE;
  protected
    procedure AdjustClientRect(var ARect: TRect); override;
    function GetChildParent: TComponent; override;
    procedure GetChildren(Proc: TGetChildProc; Root: TComponent); override;
    procedure Loaded; override;
    procedure SetParent(AParent: TWinControl); override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure Resize; override;
    procedure SetController(AValue: TTyCustomStyleController); override;
    procedure StyleLayoutChanged; override;
    procedure DoEnter; override;
    procedure DoExit; override;
    procedure Paint; override;
    procedure DrawPanel(ACanvas: TCanvas; AIndex: Integer; const ARect: TRect;
      ASelected, AHasRecord: Boolean); virtual;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint): Boolean; override;
    function ChildKey(var Message: TLMKey): Boolean; override;
    { What a key pressed in a template control does (VCL's CMChildKey table): Tab and Shift+Tab
      move between the controls and across records, Enter and F2 leave edit mode, Escape
      cancels the record. Anything else stays the control's (cgkNull). }
    function ChildGridKey(AKey: Word; AShift: TShiftState): TTyDBCtrlGridKey; virtual;
  public
    procedure DoKey(AKey: TTyDBCtrlGridKey); virtual;
    { A template control has the focus. Setting it True focuses the first one, False the
      grid. }
    property EditMode: Boolean read GetEditMode write SetEditMode;
    { The other panels are painted from copies of the template, kept between paints. They
      are built again by themselves when the template's controls move, change font, text or
      style, and when the layout or the theme changes. Call this after changing something
      else in a control of the template at run time (a picture, an image index, a property
      that is not drawn from data). }
    procedure InvalidateReplicas;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function GetStyleTypeKey: string; override;
    function PanelRect(AIndex: Integer): TRect;
    property Panel: TWinControl read FPanel;
    property PanelCount: Integer read GetPanelCount;
    property PanelIndex: Integer read GetPanelIndex write SetPanelIndex;
    property DataSource: TDataSource read GetDataSource write SetDataSource;
    property RowCount: Integer read FRowCount write SetRowCount default 3;
    property ColCount: Integer read FColCount write SetColCount default 1;
    property PanelWidth: Integer read FPanelWidth write SetPanelWidth default 200;
    property PanelHeight: Integer read FPanelHeight write SetPanelHeight default 72;
    property Orientation: TTyDBCtrlGridOrientation read FOrientation write SetOrientation
      default cgoVertical;
    property PanelBorder: TTyDBCtrlGridBorder read FPanelBorder write SetPanelBorder
      default cgbSingle;
    property SelectedColor: TColor read GetSelectedColor write SetSelectedColor stored False;
    property AllowInsert: Boolean read FAllowInsert write FAllowInsert default True;
    property AllowDelete: Boolean read FAllowDelete write FAllowDelete default True;
    property OnPaintPanel: TTyDBCtrlGridPaintPanelEvent read FOnPaintPanel write FOnPaintPanel;
    property TabStop default True;
  end;

  TTyDBCtrlGrid = class(TTyCustomDBCtrlGrid)
  published
    property Version;
    property Align;
    property Anchors;
    property BorderSpacing;
    property Constraints;
    property DataSource;
    property RowCount;
    property ColCount;
    property Orientation;
    property PanelWidth;
    property PanelHeight;
    property PanelBorder;
    property AllowInsert;
    property AllowDelete;
    property SelectedColor;
    property Enabled;
    property Font;
    property ParentFont;
    property ParentShowHint;
    property ShowHint;
    property PopupMenu;
    property TabOrder;
    property TabStop;
    property Visible;
    property StyleClass;
    property StyleOverride;
    property Controller;
    property OnClick;
    property OnDblClick;
    property OnEnter;
    property OnExit;
    property OnKeyDown;
    property OnKeyUp;
    property OnKeyPress;
    property OnMouseDown;
    property OnMouseMove;
    property OnMouseUp;
    property OnMouseWheel;
    property OnMouseWheelDown;
    property OnMouseWheelUp;
    property OnPaintPanel;
    property OnResize;
  end;

implementation

uses
  Math, TypInfo, DBCtrls, LCLIntf, LCLType,
  tyControls.Types, tyControls.Painter, tyControls.StyleModel, tyControls.ColorMath,
  tyControls.Css.Parser, tyControls.RichEdit, tyControls.Edit, tyControls.DB.Common;

const
  CSelectedToken = '--dbctrlgrid-selected-bg';

type
  TControlAccess = class(TControl);
  TWinControlAccess = class(TWinControl);
  TCustomControlAccess = class(TCustomControl);
  TDataLinkAccess = class(TDataLink);

  TTyDBCtrlGridLink = class(TDataLink)
  private
    FGrid: TTyCustomDBCtrlGrid;
  protected
    procedure ActiveChanged; override;
    procedure DataSetChanged; override;
    procedure DataSetScrolled(Distance: Integer); override;
    procedure RecordChanged(Field: TField); override;
  public
    constructor Create(AGrid: TTyCustomDBCtrlGrid);
  end;

  TRecordPanel = class(TTyCustomControl)
  private
    FGrid: TTyCustomDBCtrlGrid;
    procedure CMControlListChange(var Message: TLMessage); message CM_CONTROLLISTCHANGE;
  protected
    function CurrentStates: TTyStateSet; override;
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    function GetStyleTypeKey: string; override;
  end;

  { A detached copy of the template for one non-current panel, kept between paints (#532).
    Its controls read their own record through their own links (on the grid's replica
    source), so focus, selection and pending edits in the live controls do not depend on
    painting. The links' OnDataChange is held off between refreshes: the dataset's events
    would make every replica read the current record again; Refresh reads the panel's own.
    OnUpdateData is off for good: a replica never writes. }
  TPanelReplica = class
  private
    FGrid: TTyCustomDBCtrlGrid;
    FSource: TDataSource;
    FRoot: TRecordPanel;
    FOrigins, FCopies, FLinks: TFPList;
    FHandlers: array of TNotifyEvent;
    FDirty: Boolean;
    FRecord: TBookmark;    { the one it shows }
    procedure SuppressMethods(Writer: TWriter; Instance: TPersistent;
      PropInfo: PPropInfo; const MethodValue, DefMethodValue: TMethod; var Handled: Boolean);
    procedure CopyChildren(ALive, ACopy: TWinControl);
    procedure CopyReferences(ALive, ACopy: TControl; ASource: TDataSource);
  public
    constructor Create(AGrid: TTyCustomDBCtrlGrid; ASource: TDataSource);
    destructor Destroy; override;
    { Read the record the grid's link has active now, if it does not show that already. }
    procedure Refresh;
    procedure Paint(ACanvas: TCanvas; const ARect: TRect);
    property Dirty: Boolean read FDirty write FDirty;
  end;

function ControlLink(AControl: TControl): TDataLink;
begin
  Result := TDataLink(Pointer(AControl.Perform(CM_GETDATALINK, 0, 0)));
end;

constructor TRecordPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  { csNoDesignVisible: the designer shows a hidden control unless told not to, and there the
    template is the grid's own children (#532). }
  ControlStyle := ControlStyle + [csAcceptsControls, csNoDesignSelectable, csNoDesignVisible]
    - [csSetCaption];
  TabStop := False;
end;

function TRecordPanel.GetStyleTypeKey: string;
begin
  Result := 'TyDBCtrlGridPanel';
end;

function TRecordPanel.CurrentStates: TTyStateSet;
begin
  Result := inherited CurrentStates;
  if (FGrid <> nil) and (FGrid.PanelIndex >= 0) then Include(Result, tysSelected);
end;

procedure TRecordPanel.CMControlListChange(var Message: TLMessage);
begin
  inherited;
  if (FGrid = nil) or (csDestroying in FGrid.ComponentState) then Exit;
  if Message.LParam <> 0 then
    FGrid.UpdateChildSources(TControl(Pointer(Message.WParam)), nil, FGrid.DataSource)
  else if FGrid.DataSource <> nil then
    FGrid.UpdateChildSources(TControl(Pointer(Message.WParam)), FGrid.DataSource, nil);
  FGrid.Invalidate;
end;

procedure TRecordPanel.Paint;
begin
  if FGrid <> nil then
    FGrid.DrawPanel(Canvas, FGrid.PanelIndex, ClientRect, FGrid.PanelIndex >= 0,
      FGrid.PanelIndex >= 0);
end;

constructor TPanelReplica.Create(AGrid: TTyCustomDBCtrlGrid; ASource: TDataSource);
var
  I: Integer;
begin
  inherited Create;
  FOrigins := TFPList.Create;
  FCopies := TFPList.Create;
  FLinks := TFPList.Create;
  FGrid := AGrid;
  FRoot := TRecordPanel.Create(nil);
  FRoot.Font.PixelsPerInch := AGrid.Panel.Font.PixelsPerInch;
  FRoot.Font.Assign(AGrid.Panel.Font);
  FRoot.Enabled := AGrid.IsEnabled;
  FRoot.Controller := AGrid.ActiveController;
  FRoot.StyleClass := AGrid.StyleClass;
  FRoot.SetBounds(0, 0, AGrid.Panel.Width, AGrid.Panel.Height);
  FRoot.DisableAlign;
  FSource := ASource;
  CopyChildren(AGrid.ItemControls, FRoot);
  for I := 0 to FOrigins.Count - 1 do
    CopyReferences(TControl(FOrigins[I]), TControl(FCopies[I]), AGrid.DataSource);
  FDirty := True;
end;

destructor TPanelReplica.Destroy;
begin
  FRoot.Free;
  FLinks.Free;
  FCopies.Free;
  FOrigins.Free;
  inherited Destroy;
end;

procedure TPanelReplica.SuppressMethods(Writer: TWriter; Instance: TPersistent;
  PropInfo: PPropInfo; const MethodValue, DefMethodValue: TMethod; var Handled: Boolean);
begin
  Handled := True;
end;

{ An editor AParent has open: it stands in for something the current record shows while the
  user edits it, and is no part of the template (#717). A grid says which one it is; it may be
  the application's (OnCreateEditLink, OnSelectEditor), which nothing marks, and AChild, what the
  grid holds, that control or the one it stands on (#741). The others open the edit a name is
  changed in, or a filter typed in, which they made for themselves. csNoDesignVisible marks the
  parts a control makes for itself; its owner alone does not tell, as code may create a control
  with the panel it goes on as its owner. Scroll bars, arrows and a "more" button have the mark
  as well, but a copy shows those, so only an edit counts. }
function IsOpenEditorOf(AParent: TWinControl; AChild: TControl): Boolean;
var
  Host: ITyCellEditorHost;
begin
  Result := (AChild.Owner = AParent) and (csNoDesignVisible in AChild.ControlStyle) and
    (AChild is TTyCustomEdit);
  if Result or not (AChild is TWinControl) or
    not Supports(AParent, ITyCellEditorHost, Host) then Exit;
  Result := TWinControl(AChild).ContainsControl(Host.InplaceEditor);     { nil: no }
end;

procedure TPanelReplica.CopyChildren(ALive, ACopy: TWinControl);
var
  I, BuiltIns: Integer;
  Live, Copy: TControl;
  Writer: TWriter;
  Stream: TMemoryStream;
begin
  BuiltIns := ACopy.ControlCount;
  for I := 0 to ALive.ControlCount - 1 do
  begin
    Live := ALive.Controls[I];
    if not Live.Visible or (Live is TTyCustomDBCtrlGrid) or FGrid.IsInternal(Live) then Continue;
    if (I < BuiltIns) and (Live.Owner = ALive) and
      (Live.ClassType = ACopy.Controls[I].ClassType) then Continue;
    if IsOpenEditorOf(ALive, Live) then Continue;
    Copy := TControlClass(Live.ClassType).Create(FRoot);
    Copy.Parent := ACopy;
    Stream := TMemoryStream.Create;
    try
      Writer := TWriter.Create(Stream, 1024);
      try
        Writer.IgnoreChildren := True;
        Writer.OnWriteMethodProperty := @SuppressMethods;
        Writer.WriteRootComponent(Live);
      finally
        Writer.Free;
      end;
      Stream.Position := 0;
      Stream.ReadComponent(Copy);
      { References are remapped by instance below. Discard the root reader's
        generated name, which can be identical for multiple unnamed controls. }
      Copy.Name := '';
    finally
      Stream.Free;
    end;
    { The LFM stores logical font sizes and the reader creates a design-PPI font.
      The live template is already scaled to this monitor. }
    TControlAccess(Copy).Font.PixelsPerInch := TControlAccess(Live).Font.PixelsPerInch;
    TControlAccess(Copy).Font.Assign(TControlAccess(Live).Font);
    Copy.SetBounds(Live.Left, Live.Top, Live.Width, Live.Height);
    FOrigins.Add(Live);
    FCopies.Add(Copy);
    if Live is TWinControl then
    begin
      TWinControl(Copy).DisableAlign;
      CopyChildren(TWinControl(Live), TWinControl(Copy));
    end;
  end;
end;

procedure TPanelReplica.CopyReferences(ALive, ACopy: TControl; ASource: TDataSource);
var
  Props: PPropList;
  I, Count, Index: Integer;
  Value: TObject;
  Link: TDataLink;
begin
  Count := GetPropList(ALive, Props);
  try
    for I := 0 to Count - 1 do
    begin
      if (Props^[I]^.PropType^.Kind <> tkClass) or (Props^[I]^.SetProc = nil) or
        SameText(Props^[I]^.Name, 'Action') or SameText(Props^[I]^.Name, 'DataSource') then
        Continue;
      Value := GetObjectProp(ALive, Props^[I]);
      if not (Value is TComponent) then Continue;
      Index := FOrigins.IndexOf(Value);
      if Index >= 0 then Value := TObject(FCopies[Index]);
      SetObjectProp(ACopy, Props^[I], Value);
    end;
  finally
    FreeMem(Props);
  end;

  Link := ControlLink(ALive);
  if (Link = nil) or (Link.DataSource <> ASource) then Exit;
  Link := ControlLink(ACopy);
  if Link = nil then Exit;
  Index := FLinks.Add(Link);
  SetLength(FHandlers, FLinks.Count);
  FHandlers[Index] := nil;
  if Link is TFieldDataLink then
  begin
    FHandlers[Index] := TFieldDataLink(Link).OnDataChange;
    TFieldDataLink(Link).OnDataChange := nil;
    TFieldDataLink(Link).OnUpdateData := nil;
  end;
  if IsPublishedProp(ACopy, 'DataSource') then
    SetObjectProp(ACopy, 'DataSource', FSource)
  else
    Link.DataSource := FSource;
end;

procedure TPanelReplica.Refresh;
var
  I: Integer;
  Link: TDataLink;
  Here: TBookmark;
begin
  { The window over the records may have moved, which nobody tells: this grid was sized, or another
    control on the dataset needs more records, or fewer. }
  Here := FGrid.FDataLink.DataSet.GetBookmark;
  if not FDirty and (Here <> nil) and
    TyDBSameBookmark(FGrid.FDataLink.DataSet, FRecord, Here, False) then Exit;
  FRecord := Here;
  for I := 0 to FLinks.Count - 1 do
  begin
    Link := TDataLink(FLinks[I]);
    if Link is TFieldDataLink then
    begin
      TFieldDataLink(Link).OnDataChange := FHandlers[I];
      try
        TDataLinkAccess(Link).RecordChanged(nil);
      finally
        TFieldDataLink(Link).OnDataChange := nil;
      end;
    end
    else
      TDataLinkAccess(Link).RecordChanged(nil);
  end;
  FDirty := False;
end;

procedure PaintReplicaChildren(ACanvas: TCanvas; AParent: TWinControl;
  const AScale: TTyCanvasScale);
var
  I, Saved: Integer;
  Child: TControl;
  ChildCanvas: TCanvas;
  R: TRect;
  DC: HDC;
begin
  DC := ACanvas.Handle;
  for I := 0 to AParent.ControlCount - 1 do
  begin
    Child := AParent.Controls[I];
    if not Child.Visible or (Child.Width <= 0) or (Child.Height <= 0) then Continue;
    if Child is TCustomControl then ChildCanvas := TCustomControlAccess(Child).Canvas
    else if Child is TGraphicControl then ChildCanvas := TGraphicControl(Child).Canvas
    else Continue;
    R := TyCanvasRect(ACanvas, Child.BoundsRect);
    Saved := SaveDC(DC);
    try
      TyRegisterRasterCanvas(ChildCanvas, AScale);
      MoveWindowOrg(DC, R.Left, R.Top);
      IntersectClipRect(DC, 0, 0, R.Right - R.Left, R.Bottom - R.Top);
      if Child is TCustomControl then
      begin
        if Child is TTyCustomRichEdit then TTyCustomRichEdit(Child).FinishLoading;
        TCustomControlAccess(Child).PaintWindow(DC);
        PaintReplicaChildren(ACanvas, TWinControl(Child), AScale);
      end
      else
        Child.Perform(LM_PAINT, WParam(DC), 0);
    finally
      TyUnregisterRasterCanvas(ChildCanvas);
      RestoreDC(DC, Saved);
    end;
  end;
end;

procedure TPanelReplica.Paint(ACanvas: TCanvas; const ARect: TRect);
var
  Saved: Integer;
  DC: HDC;
  R: TRect;
begin
  DC := ACanvas.Handle;
  R := TyCanvasRect(ACanvas, ARect);
  Saved := SaveDC(DC);
  try
    MoveWindowOrg(DC, R.Left, R.Top);
    IntersectClipRect(DC, 0, 0, R.Right - R.Left, R.Bottom - R.Top);
    PaintReplicaChildren(ACanvas, FRoot, TyCanvasDeviceScale(ACanvas));
  finally
    RestoreDC(DC, Saved);
  end;
end;

constructor TTyDBCtrlGridLink.Create(AGrid: TTyCustomDBCtrlGrid);
begin
  inherited Create;
  FGrid := AGrid;
  VisualControl := True;
end;

procedure TTyDBCtrlGridLink.ActiveChanged;
begin
  inherited ActiveChanged;
  { #776: the window begins at the first record now. A dataset that was open before may be on one
    that is further down than the panels go. }
  if TyDBHasData(Self) and (ActiveRecord >= BufferCount) then
    FirstRecord := ActiveRecord - BufferCount + 1;
  { The replicas' links follow the dataset themselves (their fields are dropped on a close);
    the replicas are built again at the next paint, outside this event: the dataset is
    walking its data sources now, and must not lose one under its loop. }
  FGrid.FReplicasStale := True;
  FGrid.UpdatePanels;
end;

procedure TTyDBCtrlGridLink.DataSetChanged;
begin
  inherited DataSetChanged;
  FGrid.MarkReplicasDirty;
  FGrid.UpdatePanels;
end;

procedure TTyDBCtrlGridLink.DataSetScrolled(Distance: Integer);
begin
  { Distance 0: the window holds the same records, only the current one moved. The panel it
    left may hold an edit made while it was live. }
  if Distance <> 0 then
    FGrid.MarkReplicasDirty
  else
    FGrid.MarkReplicaDirty(FGrid.FLastCurrent);
  FGrid.UpdatePanels;
end;

procedure TTyDBCtrlGridLink.RecordChanged(Field: TField);
begin
  inherited RecordChanged(Field);
  FGrid.MarkReplicaDirty(FGrid.PanelIndex);
  if Field <> nil then FGrid.Invalidate;
end;

constructor TTyCustomDBCtrlGrid.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  { The designer drops a control only into a container the form owns: the grid (#532). At run
    time nothing is dropped, and a form read there puts the template into the live panel. }
  ControlStyle := ControlStyle - [csSetCaption] + [csAcceptsControls, csOpaque];
  TabStop := True;
  FAllowInsert := True;
  FAllowDelete := True;
  FColCount := 1;
  FRowCount := 3;
  FPanelWidth := 200;
  FPanelHeight := 72;
  FPanelBorder := cgbSingle;
  FReplicas := TFPList.Create;
  FLastCurrent := -1;
  FDataLink := TTyDBCtrlGridLink.Create(Self);
  FPanel := TRecordPanel.Create(Self);
  TRecordPanel(FPanel).FGrid := Self;
  FPanel.Parent := Self;
  FScrollBar := TTyScrollBar.Create(Self);
  FScrollBar.ControlStyle := FScrollBar.ControlStyle + [csNoDesignSelectable];
  FScrollBar.Parent := Self;
  FScrollBar.AutoHide := sbahNever;
  FScrollBar.AnimationsEnabled := False;
  FScrollBar.BuiltIn := True;
  FScrollBar.OnChange := @ScrollBarChanged;
  ResizeToPanels;
  if Application <> nil then Application.AddOnKeyDownBeforeHandler(@AppKeyDownBefore);
end;

destructor TTyCustomDBCtrlGrid.Destroy;
begin
  if Application <> nil then Application.RemoveOnKeyDownBeforeHandler(@AppKeyDownBefore);
  if FPanel <> nil then TRecordPanel(FPanel).FGrid := nil;
  FreeAndNil(FDataLink);
  FreeReplicas(True);
  FreeAndNil(FReplicas);
  inherited Destroy;
end;

function TTyCustomDBCtrlGrid.GetStyleTypeKey: string;
begin
  Result := 'TyDBCtrlGrid';
end;

{ #532. In the designer the template's controls are the grid's own children, laid out in the
  first panel (AdjustClientRect), so the designer can drop, move, select and delete them; at
  run time a form read puts them into the live panel. Either way they are written once, as the
  grid's children: the same form text in both, and the text forms written before. }
function TTyCustomDBCtrlGrid.GetChildParent: TComponent;
begin
  Result := ItemControls;
end;

procedure TTyCustomDBCtrlGrid.GetChildren(Proc: TGetChildProc; Root: TComponent);
begin
  { TWinControl.GetChildren passes only what Root owns: the panel and the scroll bar, the
    grid's own, never go out. }
  if csDesigning in ComponentState then
    inherited GetChildren(Proc, Root)
  else
    TWinControlAccess(FPanel).GetChildren(Proc, Root);
end;

function TTyCustomDBCtrlGrid.ItemControls: TWinControl;
begin
  if csDesigning in ComponentState then Result := Self else Result := FPanel;
end;

function TTyCustomDBCtrlGrid.IsInternal(AControl: TControl): Boolean;
begin
  Result := (AControl <> nil) and ((AControl = FPanel) or (AControl = FScrollBar));
end;

procedure TTyCustomDBCtrlGrid.UpdateItemSources(AOld, ANew: TDataSource);
var
  I: Integer;
  Items: TWinControl;
begin
  Items := ItemControls;
  for I := 0 to Items.ControlCount - 1 do
    if not IsInternal(Items.Controls[I]) then
      UpdateChildSources(Items.Controls[I], AOld, ANew);
end;

{ The template's tab order in the designer is what the panel has at run time: the panel and the
  scroll bar, which the grid holds before any of them, go after them. }
procedure TTyCustomDBCtrlGrid.MoveInternalsLast;
begin
  if (FPanel = nil) or (FScrollBar = nil) then Exit;
  FPanel.TabOrder := High(TTabOrder);
  FScrollBar.TabOrder := High(TTabOrder);
end;

procedure TTyCustomDBCtrlGrid.CMControlListChange(var Message: TLMessage);
var
  Child: TControl;
begin
  inherited;
  if not (csDesigning in ComponentState) or (csDestroying in ComponentState) or
    (FPanel = nil) or (FScrollBar = nil) then Exit;
  Child := TControl(Pointer(Message.WParam));
  if IsInternal(Child) then Exit;
  if Message.LParam <> 0 then
    UpdateChildSources(Child, nil, DataSource)
  else if DataSource <> nil then
    UpdateChildSources(Child, DataSource, nil);
  Invalidate;
end;

procedure TTyCustomDBCtrlGrid.CMControlChange(var Message: TLMessage);
begin
  inherited;
  if (csDesigning in ComponentState) and (Message.LParam <> 0) and
    not IsInternal(TControl(Pointer(Message.WParam))) then
    MoveInternalsLast;
end;

procedure TTyCustomDBCtrlGrid.AdjustClientRect(var ARect: TRect);
var
  Cell: TPoint;
begin
  inherited AdjustClientRect(ARect);
  { In the designer the children are the first panel's: an Align or an Anchor is relative to
    it, as it is to the live panel at run time. }
  if csDesigning in ComponentState then
  begin
    Cell := CellExtent(ARect.Right - ARect.Left, ARect.Bottom - ARect.Top);
    ARect := Rect(0, 0, Cell.X, Cell.Y);
  end;
end;

{ One panel's size for a client area AViewWidth x AViewHeight: PanelWidth x PanelHeight at the
  grid's PPI, clamped to the area left beside the scroll bar. UpdateLayout lays the panels out
  with it, and the designer's template area is the same rectangle. }
function TTyCustomDBCtrlGrid.CellExtent(AViewWidth, AViewHeight: Integer): TPoint;
var
  ScrollSize: Integer;
begin
  ScrollSize := Max(1, MulDiv(StyleMetric('--scrollbar-size', TyScrollbarSize),
    Font.PixelsPerInch, TyDesignPPI));
  if FOrientation = cgoVertical then Dec(AViewWidth, ScrollSize)
  else Dec(AViewHeight, ScrollSize);
  Result.X := Max(1, Min(AViewWidth, MulDiv(FPanelWidth, Font.PixelsPerInch, TyDesignPPI)));
  Result.Y := Max(1, Min(AViewHeight, MulDiv(FPanelHeight, Font.PixelsPerInch, TyDesignPPI)));
end;

procedure TTyCustomDBCtrlGrid.Loaded;
begin
  inherited Loaded;
  { The template's tab order as the form file gives it (VCL's ReadState: FPanel.FixupTabList).
    The panel is not read itself, so LCL's Loaded never sorts it; the grid does in the
    designer, where the template is its own. }
  if not (csDesigning in ComponentState) then TWinControlAccess(FPanel).FixupTabList;
  UpdateItemSources(nil, DataSource);
  UpdateLayout;
end;

procedure TTyCustomDBCtrlGrid.SetParent(AParent: TWinControl);
begin
  inherited SetParent(AParent);
  UpdateLayout;
end;

procedure TTyCustomDBCtrlGrid.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (FDataLink <> nil) and (AComponent = DataSource) then
    SetDataSource(nil);
end;

procedure TTyCustomDBCtrlGrid.CMGetDataLink(var Message: TLMessage);
begin
  Message.Result := PtrUInt(FDataLink);
end;

function TTyCustomDBCtrlGrid.GetDataSource: TDataSource;
begin
  Result := FDataLink.DataSource;
end;

procedure TTyCustomDBCtrlGrid.SetDataSource(AValue: TDataSource);
var
  Old: TDataSource;
begin
  Old := DataSource;
  if Old = AValue then Exit;
  ChangeDataSource(Self, FDataLink, AValue);
  UpdateItemSources(Old, AValue);
  UpdatePanels;
end;

procedure TTyCustomDBCtrlGrid.UpdateChildSources(AControl: TControl;
  AOld, ANew: TDataSource);
var
  Link: TDataLink;
  I: Integer;
begin
  if AControl is TTyCustomDBCtrlGrid then Exit;
  Link := ControlLink(AControl);
  if (Link <> nil) and ((Link.DataSource = AOld) or (Link.DataSource = nil)) then
  begin
    if IsPublishedProp(AControl, 'DataSource') then SetObjectProp(AControl, 'DataSource', ANew)
    else Link.DataSource := ANew;
  end;
  if AControl is TWinControl then
    for I := 0 to TWinControl(AControl).ControlCount - 1 do
      UpdateChildSources(TWinControl(AControl).Controls[I], AOld, ANew);
end;

procedure TTyCustomDBCtrlGrid.ResizeToPanels;
var
  W, H, ScrollSize: Integer;
begin
  if csLoading in ComponentState then Exit;
  if Align = alNone then
  begin
    ScrollSize := Max(1, MulDiv(StyleMetric('--scrollbar-size', TyScrollbarSize),
      Font.PixelsPerInch, TyDesignPPI));
    W := MulDiv(FPanelWidth, Font.PixelsPerInch, TyDesignPPI) * FColCount;
    H := MulDiv(FPanelHeight, Font.PixelsPerInch, TyDesignPPI) * FRowCount;
    if FOrientation = cgoVertical then Inc(W, ScrollSize)
    else Inc(H, ScrollSize);
    SetBounds(Left, Top, W, H);
  end;
  UpdateLayout;
  { The designer's item area (AdjustClientRect) follows the panel size. }
  if csDesigning in ComponentState then ReAlign;
end;

procedure TTyCustomDBCtrlGrid.Resize;
begin
  inherited Resize;
  UpdateLayout;
end;

procedure TTyCustomDBCtrlGrid.SetController(AValue: TTyCustomStyleController);
begin
  inherited SetController(AValue);
  FReplicasStale := True;
  if FPanel <> nil then TRecordPanel(FPanel).Controller := AValue;
  if FScrollBar <> nil then FScrollBar.Controller := AValue;
end;

procedure TTyCustomDBCtrlGrid.StyleLayoutChanged;
var
  Ink: TTyColor;
begin
  inherited StyleLayoutChanged;
  if FScrollBar <> nil then FScrollBar.Invalidate;   // its arrows (#753)
  FReplicasStale := True;
  if FPanel <> nil then
  begin
    TRecordPanel(FPanel).StyleClass := StyleClass;
    if OwnStyleColor(CSelectedToken, Ink) then
      TRecordPanel(FPanel).StyleOverride := 'background: ' + TyColorToHex(Ink)
    else
      TRecordPanel(FPanel).StyleOverride := '';
  end;
  UpdateLayout;
end;

procedure TTyCustomDBCtrlGrid.DoEnter;
begin
  inherited DoEnter;
  FPanel.Invalidate;
end;

procedure TTyCustomDBCtrlGrid.DoExit;
begin
  inherited DoExit;
  FPanel.Invalidate;
end;

procedure TTyCustomDBCtrlGrid.UpdateLayout;
var
  ScrollSize, ViewWidth, ViewHeight: Integer;
  Cell: TPoint;
begin
  if (FScrollBar = nil) or FUpdatingLayout or (csLoading in ComponentState) or
    (csDestroying in ComponentState) then Exit;
  FUpdatingLayout := True;
  try
    ScrollSize := Max(1, MulDiv(StyleMetric('--scrollbar-size', TyScrollbarSize),
      Font.PixelsPerInch, TyDesignPPI));
    ViewWidth := ClientWidth;
    ViewHeight := ClientHeight;
    if FOrientation = cgoVertical then
    begin
      FScrollBar.Kind := sbVertical;
      Dec(ViewWidth, ScrollSize);
      FScrollBar.SetBounds(Max(0, ViewWidth), 0, ScrollSize, ViewHeight);
    end
    else
    begin
      FScrollBar.Kind := sbHorizontal;
      Dec(ViewHeight, ScrollSize);
      FScrollBar.SetBounds(0, Max(0, ViewHeight), ViewWidth, ScrollSize);
    end;
    Cell := CellExtent(ClientWidth, ClientHeight);
    FCellWidth := Cell.X;
    FCellHeight := Cell.Y;
    FVisibleCols := EnsureRange(ViewWidth div FCellWidth, 1, FColCount);
    FVisibleRows := EnsureRange(ViewHeight div FCellHeight, 1, FRowCount);
    FDataLink.BufferCount := FVisibleCols * FVisibleRows;
  finally
    FUpdatingLayout := False;
  end;
  UpdatePanels;
end;

function TTyCustomDBCtrlGrid.PanelRect(AIndex: Integer): TRect;
var
  X, Y: Integer;
begin
  if (AIndex < 0) or (AIndex >= FVisibleCols * FVisibleRows) then
    Exit(Rect(0, 0, 0, 0));
  if FOrientation = cgoVertical then
  begin
    X := AIndex mod FVisibleCols;
    Y := AIndex div FVisibleCols;
  end
  else
  begin
    X := AIndex div FVisibleRows;
    Y := AIndex mod FVisibleRows;
  end;
  Result := Bounds(X * FCellWidth, Y * FCellHeight, FCellWidth, FCellHeight);
end;

function TTyCustomDBCtrlGrid.PanelAt(X, Y: Integer): Integer;
begin
  if (X < 0) or (Y < 0) or (X >= FVisibleCols * FCellWidth) or
    (Y >= FVisibleRows * FCellHeight) then Exit(-1);
  if FOrientation = cgoVertical then
    Result := (Y div FCellHeight) * FVisibleCols + X div FCellWidth
  else
    Result := (X div FCellWidth) * FVisibleRows + Y div FCellHeight;
end;

function TTyCustomDBCtrlGrid.GetPanelCount: Integer;
begin
  Result := 0;
  if TyDBHasData(FDataLink) and not FDataLink.DataSet.IsUniDirectional then
    Result := FDataLink.RecordCount;
end;

function TTyCustomDBCtrlGrid.GetPanelIndex: Integer;
begin
  Result := -1;
  if PanelCount > 0 then
    Result := EnsureRange(FDataLink.ActiveRecord, 0, PanelCount - 1);
end;

procedure TTyCustomDBCtrlGrid.SetPanelIndex(AValue: Integer);
begin
  if (AValue >= 0) and (AValue < PanelCount) and (AValue <> PanelIndex) and
    not FPaintingPanels then
    MoveBy(AValue - PanelIndex);
end;

procedure TTyCustomDBCtrlGrid.UpdatePanels;
var
  Index: Integer;
begin
  if (FScrollBar = nil) or FUpdatingLayout or FPaintingPanels or
    (csLoading in ComponentState) or (csDestroying in ComponentState) then Exit;
  TyDBFillWindow(FDataLink);
  Index := PanelIndex;
  FPanel.BoundsRect := PanelRect(Max(0, Index));
  FPanel.Visible := (Index >= 0) and not (csDesigning in ComponentState);
  FLastCurrent := Index;
  FPanel.Invalidate;
  UpdateScrollBar;
  Invalidate;
end;

procedure TTyCustomDBCtrlGrid.UpdateScrollBar;
var
  Data: TDataSet;
  CanScroll: Boolean;
begin
  if FUpdatingBar then Exit;
  FUpdatingBar := True;
  try
    Data := FDataLink.DataSet;
    CanScroll := (PanelCount > 0);
    FScrollBar.Enabled := CanScroll;
    if not CanScroll then
    begin
      FScrollBar.Max := 0;
      FScrollBar.Position := 0;
    end
    else if Data.IsSequenced then
    begin
      FScrollBar.Max := Max(0, Data.RecordCount - 1);
      FScrollBar.PageSize := FDataLink.BufferCount;
      FScrollBar.LargeChange := FDataLink.BufferCount;
      FScrollBar.Position := Max(0, TyDBRecordNumber(FDataLink) - 1);
    end
    else
    begin
      FScrollBar.Max := 4;
      FScrollBar.PageSize := 0;
      FScrollBar.LargeChange := 2;
      if Data.BOF then FScrollBar.Position := 0
      else if Data.EOF then FScrollBar.Position := 4
      else FScrollBar.Position := 2;
    end;
    FBarPosition := FScrollBar.Position;
  finally
    FUpdatingBar := False;
  end;
end;

procedure TTyCustomDBCtrlGrid.ScrollBarChanged(Sender: TObject);
var
  Data: TDataSet;
  Step: Integer;
begin
  if FUpdatingBar or FPaintingPanels or (PanelCount = 0) then Exit;
  Data := FDataLink.DataSet;
  Step := FScrollBar.Position - FBarPosition;
  { #793: a step goes on from a new record as the keys do. Its number is that of the one below. }
  if Data.IsSequenced and (Data.State = dsInsert) and not FScrollBar.Dragging
    and ((Abs(Step) = 1) or (Abs(Step) = FScrollBar.LargeChange)) then
    MoveBy(Step)
  else if Data.IsSequenced then
    Data.RecNo := FScrollBar.Position + 1
  else if FScrollBar.Position < 2 then
    MoveBy(-1)
  else if FScrollBar.Position > 2 then
    MoveBy(1);
  UpdateScrollBar;
end;

procedure TTyCustomDBCtrlGrid.SetRowCount(AValue: Integer);
begin
  AValue := EnsureRange(AValue, 1, 256);
  if FRowCount = AValue then Exit;
  FRowCount := AValue;
  ResizeToPanels;
end;

procedure TTyCustomDBCtrlGrid.SetColCount(AValue: Integer);
begin
  AValue := EnsureRange(AValue, 1, 256);
  if FColCount = AValue then Exit;
  FColCount := AValue;
  ResizeToPanels;
end;

procedure TTyCustomDBCtrlGrid.SetPanelWidth(AValue: Integer);
begin
  AValue := EnsureRange(AValue, 1, 32767);
  if FPanelWidth = AValue then Exit;
  FPanelWidth := AValue;
  ResizeToPanels;
end;

procedure TTyCustomDBCtrlGrid.SetPanelHeight(AValue: Integer);
begin
  AValue := EnsureRange(AValue, 1, 32767);
  if FPanelHeight = AValue then Exit;
  FPanelHeight := AValue;
  ResizeToPanels;
end;

procedure TTyCustomDBCtrlGrid.SetOrientation(AValue: TTyDBCtrlGridOrientation);
begin
  if FOrientation = AValue then Exit;
  FOrientation := AValue;
  ResizeToPanels;
end;

procedure TTyCustomDBCtrlGrid.SetPanelBorder(AValue: TTyDBCtrlGridBorder);
begin
  if FPanelBorder = AValue then Exit;
  FPanelBorder := AValue;
  FPanel.Invalidate;
  Invalidate;
end;

function TTyCustomDBCtrlGrid.GetSelectedColor: TColor;
var
  Ink: TTyColor;
begin
  if OwnStyleColor(CSelectedToken, Ink) then Result := TyColorToLCL(Ink)
  else Result := clDefault;
end;

procedure TTyCustomDBCtrlGrid.SetSelectedColor(AValue: TColor);
var
  CSS: string;
begin
  CSS := '';
  if AValue <> clDefault then
    CSS := TyColorToHex(TyColorFromLCL(AValue), False);
  StyleOverride := TyOverrideWith(StyleOverride, CSelectedToken, CSS);
  FPanel.Invalidate;
end;

procedure TTyCustomDBCtrlGrid.DrawPanel(ACanvas: TCanvas; AIndex: Integer;
  const ARect: TRect; ASelected, AHasRecord: Boolean);
var
  Painter: TTyPainter;
  Style: TTyStyleSet;
  States: TTyStateSet;
  SelectedInk: TTyColor;
begin
  States := [];
  if ASelected then Include(States, tysSelected);
  if ASelected and Focused then Include(States, tysFocused);
  if not Enabled then Include(States, tysDisabled);
  Style := PartStyle('TyDBCtrlGridPanel', StyleClass, States);
  if ASelected and OwnStyleColor(CSelectedToken, SelectedInk) then
  begin
    Style.Background.Kind := tfkSolid;
    Style.Background.Color := SelectedInk;
  end;
  if FPanelBorder = cgbNone then Style.BorderWidth := 0;
  Painter := TTyPainter.Create;
  try
    Painter.BeginPaint(ACanvas, ARect, Font.PixelsPerInch);
    DrawFrame(Painter, Rect(0, 0, ARect.Right - ARect.Left, ARect.Bottom - ARect.Top), Style);
    Painter.EndPaint;
  finally
    Painter.Free;
  end;
  if AHasRecord and Assigned(FOnPaintPanel) then
    FOnPaintPanel(Self, ACanvas, AIndex, TyCanvasRect(ACanvas, ARect), ASelected);
end;

procedure TTyCustomDBCtrlGrid.Paint;
var
  Painter: TTyPainter;
  I, Count, Current, Saved, PaintDC: Integer;
  R, ClipR: TRect;
  UseReplicas: Boolean;
  Key: string;
  Replica: TPanelReplica;
begin
  if FPaintingPanels or (FVisibleRows * FVisibleCols = 0) then Exit;
  Painter := TTyPainter.Create;
  try
    Painter.BeginPaint(Canvas, ClientRect, Font.PixelsPerInch);
    DrawFrame(Painter, ClientRect, CurrentStyle);
    Painter.EndPaint;
  finally
    Painter.Free;
  end;
  Count := PanelCount;
  Current := PanelIndex;
  { The window has moved without a word: the live panel goes where its record is now. }
  if Current <> FLastCurrent then UpdatePanels;
  FPaintingPanels := True;
  try
    if FReplicasStale then
    begin
      FreeReplicas;
      FReplicasStale := False;
    end;
    UseReplicas := (Count > 1) and HasTemplateControls;
    if UseReplicas then
    begin
      Key := ReplicaKey;
      if Key <> FReplicaKey then
      begin
        FreeReplicas;
        FReplicaKey := Key;
      end;
    end;
    for I := 0 to FVisibleRows * FVisibleCols - 1 do
    begin
      if (I = Current) and not (csDesigning in ComponentState) then Continue;
      R := PanelRect(I);
      ClipR := TyCanvasRect(Canvas, R);
      if not RectVisible(Canvas.Handle, ClipR) then Continue;
      if (I = 0) and (csDesigning in ComponentState) then
      begin
        { The template's own panel: its controls, the grid's children, paint themselves. }
        DrawPanel(Canvas, Max(Current, 0), R, Current >= 0, Current >= 0);
        Continue;
      end;
      PaintDC := SaveDC(Canvas.Handle);
      try
        IntersectClipRect(Canvas.Handle, ClipR.Left, ClipR.Top, ClipR.Right, ClipR.Bottom);
        if I < Count then
        begin
          Saved := FDataLink.ActiveRecord;
          FDataLink.ActiveRecord := I;
          try
            DrawPanel(Canvas, I, R, False, True);
            if UseReplicas then
            begin
              Replica := TPanelReplica(ReplicaFor(I));
              Replica.Refresh;
              Replica.Paint(Canvas, R);
            end;
          finally
            if TyDBHasData(FDataLink) then FDataLink.ActiveRecord := Saved;
          end;
        end
        else
          DrawPanel(Canvas, I, R, False, False);
        if csDesigning in ComponentState then HatchDesignPanel(R);
      finally
        RestoreDC(Canvas.Handle, PaintDC);
      end;
    end;
  finally
    FPaintingPanels := False;
  end;
end;

{ The copies go; their links leave the replica source (its own list, which no dataset event is
  walking: this runs at a paint or from the destructor). The source itself stays registered
  with the dataset until the grid goes (AWithSource), so no dataset's list of data sources
  changes here. }
procedure TTyCustomDBCtrlGrid.FreeReplicas(AWithSource: Boolean);
var
  I: Integer;
begin
  FReplicaKey := '';
  if FReplicas <> nil then
  begin
    for I := 0 to FReplicas.Count - 1 do
      TObject(FReplicas[I]).Free;
    FReplicas.Clear;
  end;
  if AWithSource then FreeAndNil(FReplicaSource);
end;

{ In the designer only the first panel is designed: a control put on another one is saved, but
  at run time it is cut off by the first panel's edge. The others are hatched to say so, as
  TTyControlList hatches what is outside its item. }
procedure TTyCustomDBCtrlGrid.HatchDesignPanel(const ARect: TRect);
var
  P: TTyPainter;
  Ink: TTyColor;
  X, W, H, Step: Integer;
begin
  W := ARect.Right - ARect.Left;
  H := ARect.Bottom - ARect.Top;
  Ink := CurrentStyle.TextColor;
  P := TTyPainter.Create;
  try
    P.BeginPaint(Canvas, ARect, Font.PixelsPerInch);
    Step := Max(4, P.Scale(8));
    P.BeginPath;
    X := -H;
    while X < W do
    begin
      P.MoveTo(X, H);
      P.LineTo(X + H, 0);
      Inc(X, Step);
    end;
    P.StrokePath(TyRGBA(TyRedOf(Ink), TyGreenOf(Ink), TyBlueOf(Ink), 40), 1);
    P.EndPaint;
  finally
    P.Free;
  end;
end;

procedure TTyCustomDBCtrlGrid.InvalidateReplicas;
begin
  FReplicasStale := True;
  Invalidate;
end;

procedure TTyCustomDBCtrlGrid.MarkReplicasDirty;
var
  I: Integer;
begin
  if FReplicas <> nil then
    for I := 0 to FReplicas.Count - 1 do
      if FReplicas[I] <> nil then TPanelReplica(FReplicas[I]).Dirty := True;
end;

procedure TTyCustomDBCtrlGrid.MarkReplicaDirty(AIndex: Integer);
begin
  if (FReplicas <> nil) and (AIndex >= 0) and (AIndex < FReplicas.Count) and
    (FReplicas[AIndex] <> nil) then
    TPanelReplica(FReplicas[AIndex]).Dirty := True;
end;

function TTyCustomDBCtrlGrid.ReplicaFor(AIndex: Integer): TObject;
begin
  if FReplicas.Count <= AIndex then FReplicas.Count := AIndex + 1;
  Result := TObject(FReplicas[AIndex]);
  if Result <> nil then Exit;
  if FReplicaSource = nil then
  begin
    FReplicaSource := TDataSource.Create(nil);
    FReplicaSource.AutoEdit := False;
  end;
  if FReplicaSource.DataSet <> FDataLink.DataSet then
    FReplicaSource.DataSet := FDataLink.DataSet;
  Result := TPanelReplica.Create(Self, FReplicaSource);
  FReplicas[AIndex] := Result;
end;

function TTyCustomDBCtrlGrid.HasTemplateControls: Boolean;
var
  I: Integer;
  Items: TWinControl;
begin
  Items := ItemControls;
  for I := 0 to Items.ControlCount - 1 do
    if not IsInternal(Items.Controls[I]) and Items.Controls[I].Visible then Exit(True);
  Result := False;
end;

{ What a replica copies from the template control, without writing it out: its class, place,
  look and, for a control that shows no field, its text. A change here builds the replicas
  again; a change of a data control's text is the record's, which Refresh reads. }
function ReplicaControlKey(AControl: TControl): string;

  function StrProp(const AName: string): string;
  begin
    Result := '';
    if IsPublishedProp(AControl, AName) and
      (PropType(AControl, AName) in [tkSString, tkLString, tkAString, tkUString]) then
      Result := GetStrProp(AControl, AName);
  end;

var
  F: TFont;
  Style: Integer;
begin
  F := TControlAccess(AControl).Font;
  Style := Ord(fsBold in F.Style) + 2 * Ord(fsItalic in F.Style) +
    4 * Ord(fsUnderline in F.Style) + 8 * Ord(fsStrikeOut in F.Style);
  Result := Format('%s:%d,%d,%d,%d,%d,%d,%s,%d,%d,%d,%d,%d', [AControl.ClassName,
    AControl.Left, AControl.Top, AControl.Width, AControl.Height, Ord(AControl.Visible),
    Ord(AControl.Enabled), F.Name, F.Size, Integer(F.Color), F.PixelsPerInch, Style,
    Integer(TControlAccess(AControl).Color)]);
  if ControlLink(AControl) = nil then
    Result := Result + '"' + TControlAccess(AControl).Caption + '"';
  Result := Result + '|' + StrProp('StyleClass') + '|' + StrProp('StyleOverride') + ';';
end;

function TTyCustomDBCtrlGrid.ReplicaKey: string;
var
  S: string;

  procedure Walk(AParent: TWinControl);
  var
    I: Integer;
    C: TControl;
  begin
    for I := 0 to AParent.ControlCount - 1 do
    begin
      C := AParent.Controls[I];
      if IsInternal(C) or (C is TTyCustomDBCtrlGrid) then Continue;
      S := S + ReplicaControlKey(C);
      if C is TWinControl then
      begin
        S := S + '{';
        Walk(TWinControl(C));
        S := S + '}';
      end;
    end;
  end;

begin
  S := Format('%d,%d,%d,%d,%d,%p,%s#', [FCellWidth, FCellHeight, FVisibleRows * FVisibleCols,
    Font.PixelsPerInch, Ord(IsEnabled), Pointer(ActiveController), StyleClass]);
  Walk(ItemControls);
  Result := S;
end;

procedure TTyCustomDBCtrlGrid.MoveBy(APanels: Integer);
begin
  TyDBReachGoal(FDataLink, TyDBNoteGoal(FDataLink, APanels));
end;

procedure TTyCustomDBCtrlGrid.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Index: Integer;
  Goal: TTyDBGoal;
begin
  { The user means what he sees, and the live panel stands where it was painted. #788: which record
    it is, before the grid gets the focus: the control that loses it may drop a new one. }
  Index := PanelAt(X, Y);
  Goal := Default(TTyDBGoal);
  if (Button = mbLeft) and (Index >= 0) and (Index < PanelCount) then
    Goal := TyDBNoteGoal(FDataLink, Index - FLastCurrent);
  inherited MouseDown(Button, Shift, X, Y);
  { the next press of a double click is on the record of the first }
  if (Button <> mbLeft) or ((Shift * [ssDouble, ssTriple] <> []) and FPanelsSlid) then Exit;
  if (Goal.Mark.Place <> nil) and TyDBHasData(FDataLink) then
    TyDBReachGoal(FDataLink, Goal)
  else if (Index >= 0) and (Index < PanelCount) and (Index <> FLastCurrent) then
    MoveBy(Index - FLastCurrent);
  FPanelsSlid := (Goal.Mark.Place <> nil) and (PanelIndex <> Index);
end;

procedure TTyCustomDBCtrlGrid.KeyDown(var Key: Word; Shift: TShiftState);
var
  GridKey: TTyDBCtrlGridKey;
  Data: TDataSet;
begin
  inherited KeyDown(Key, Shift);
  Data := FDataLink.DataSet;
  if (Key = 0) or FPaintingPanels or (Data = nil) or not TyDBHasData(FDataLink) or
    Data.IsUniDirectional then Exit;
  GridKey := cgkNull;
  if Shift = [] then
    case Key of
      VK_LEFT: GridKey := cgkLeft;
      VK_RIGHT: GridKey := cgkRight;
      VK_UP: GridKey := cgkUp;
      VK_DOWN: GridKey := cgkDown;
      VK_PRIOR: GridKey := cgkPageUp;
      VK_NEXT: GridKey := cgkPageDown;
      VK_HOME: GridKey := cgkHome;
      VK_END: GridKey := cgkEnd;
      VK_INSERT: GridKey := cgkInsert;
      { Not taken while browsing: the form's Cancel button still gets it. }
      VK_ESCAPE: if Data.State in dsEditModes then GridKey := cgkCancel;
      { Into the first template control; with none, Enter stays the form's. }
      VK_RETURN, VK_F2: if FirstTemplateControl <> nil then GridKey := cgkEditMode;
    end
  else if Shift = [ssCtrl] then
    case Key of
      VK_INSERT: GridKey := cgkAppend;
      VK_DELETE: GridKey := cgkDelete;
    end;
  if GridKey = cgkNull then Exit;
  DoKey(GridKey);
  Key := 0;
end;

procedure TTyCustomDBCtrlGrid.DoKey(AKey: TTyDBCtrlGridKey);
var
  Data: TDataSet;
  HInc, VInc: Integer;
begin
  Data := FDataLink.DataSet;
  if FPaintingPanels or (Data = nil) or not TyDBHasData(FDataLink) or Data.IsUniDirectional then Exit;
  if FOrientation = cgoVertical then
  begin
    HInc := 1;
    VInc := FVisibleCols;
  end
  else
  begin
    HInc := FVisibleRows;
    VInc := 1;
  end;
  case AKey of
    cgkEditMode: EditMode := not EditMode;
    cgkPriorTab: SelectNextTemplate(False);
    cgkNextTab: SelectNextTemplate(True);
    cgkLeft: MoveBy(-HInc);
    cgkRight: MoveBy(HInc);
    cgkUp, cgkScrollUp: MoveBy(-VInc);
    cgkDown, cgkScrollDown: MoveBy(VInc);
    cgkPageUp: MoveBy(-FDataLink.BufferCount);
    cgkPageDown: MoveBy(FDataLink.BufferCount);
    cgkHome: Data.First;
    cgkEnd: Data.Last;
    cgkInsert, cgkAppend:
      if FAllowInsert and Data.CanModify then
      begin
        if AKey = cgkInsert then Data.Insert else Data.Append;
        EditMode := True;
      end;
    cgkDelete:
      if FAllowDelete and Data.CanModify and not Data.IsEmpty then
      begin
        Data.Delete;
        EditMode := False;
      end;
    cgkCancel:
      begin
        if Data.State in dsEditModes then Data.Cancel;
        EditMode := False;
      end;
  end;
end;

{ #532: keys pressed in a template control, VCL's CMChildKey. VCL sends CM_CHILDKEY before the
  control's own KeyDown; LCL offers a key to the parents (ChildKey) only after the control
  passed on it. So Escape and F2 are taken before the control sees them (AppKeyDownBefore): a
  data control would use Escape to show its field again, where VCL's grid cancels the whole
  record. Tab and Enter come through ChildKey: a control that uses them itself (a memo with
  WantTabs or WantReturns -- VCL asks WM_GETDLGCODE) keeps them. }
function TTyCustomDBCtrlGrid.ChildGridKey(AKey: Word; AShift: TShiftState): TTyDBCtrlGridKey;
begin
  Result := cgkNull;
  if AShift * [ssCtrl, ssAlt, ssMeta] <> [] then Exit;
  case AKey of
    VK_TAB: if ssShift in AShift then Result := cgkPriorTab else Result := cgkNextTab;
    VK_RETURN, VK_F2: Result := cgkEditMode;
    VK_ESCAPE: Result := cgkCancel;
  end;
end;

function TTyCustomDBCtrlGrid.IsTemplateControl(AControl: TControl): Boolean;
begin
  Result := (AControl <> nil) and (AControl <> FPanel) and
    not (csDesigning in ComponentState) and FPanel.ContainsControl(AControl);
end;

{ Escape and F2 are taken from a template control only when it does not use them itself. The
  control is asked, and every control between it and the panel (an inline editor's grid, an
  editable combo's edit box), with LCL's CM_WANTSPECIALKEY: nonzero is "mine" -- the library's
  drop-downs answer it for Escape while they are open, and any LCL or third-party control that
  answers it is heard the same way. }
function TTyCustomDBCtrlGrid.TemplateControlUsesKey(AControl: TControl; AKey: Word): Boolean;
begin
  while (AControl <> nil) and (AControl <> FPanel) do
  begin
    if AControl.Perform(CM_WANTSPECIALKEY, AKey, 0) <> 0 then Exit(True);
    AControl := AControl.Parent;
  end;
  Result := False;
end;

procedure TTyCustomDBCtrlGrid.AppKeyDownBefore(Sender: TObject; var Key: Word;
  Shift: TShiftState);
var
  GridKey: TTyDBCtrlGridKey;
begin
  { Alt-key presses are menu keys; VCL's CM_CHILDKEY does not come for them either. }
  if (Key = 0) or (ssAlt in Shift) or FPaintingPanels or not (Sender is TControl) or
    not IsTemplateControl(TControl(Sender)) then Exit;
  { As VCL: the grid's OnKeyDown sees every key of a template control, Sender the control, with
    or without data; a handler that clears the key keeps it from the grid and, as in LCL's
    own key events, from the control. }
  if Assigned(OnKeyDown) then
  begin
    OnKeyDown(Sender, Key, Shift);
    if Key = 0 then Exit;
  end;
  if not TyDBHasData(FDataLink) or ((Key <> VK_ESCAPE) and (Key <> VK_F2)) then Exit;
  { A control that uses the key itself now (an open drop-down closes on Escape) says so. }
  if TemplateControlUsesKey(TControl(Sender), Key) then Exit;
  GridKey := ChildGridKey(Key, Shift);
  if GridKey = cgkNull then Exit;
  Key := 0;
  DoKey(GridKey);
end;

function TTyCustomDBCtrlGrid.ChildKey(var Message: TLMKey): Boolean;
var
  Form: TCustomForm;
  GridKey: TTyDBCtrlGridKey;
begin
  if not FPaintingPanels and TyDBHasData(FDataLink) and
    ((Message.CharCode = VK_TAB) or (Message.CharCode = VK_RETURN)) then
  begin
    Form := GetParentForm(Self);
    if (Form <> nil) and IsTemplateControl(Form.ActiveControl) then
    begin
      GridKey := ChildGridKey(Message.CharCode, GetKeyShiftState);
      if GridKey <> cgkNull then
      begin
        Message.CharCode := VK_UNKNOWN;
        DoKey(GridKey);
        Exit(True);
      end;
    end;
  end;
  Result := inherited ChildKey(Message);
end;

function TTyCustomDBCtrlGrid.GetEditMode: Boolean;
var
  Form: TCustomForm;
begin
  Form := GetParentForm(Self);
  Result := (Form <> nil) and IsTemplateControl(Form.ActiveControl);
end;

function TTyCustomDBCtrlGrid.FirstTemplateControl: TWinControl;
var
  Wrap: Integer;
begin
  Result := FindNextTemplate(nil, True, Wrap);
end;

procedure TTyCustomDBCtrlGrid.SetEditMode(AValue: Boolean);
var
  Control: TWinControl;
begin
  if GetEditMode = AValue then Exit;
  if AValue then
  begin
    Control := FirstTemplateControl;
    if (Control <> nil) and Control.CanFocus then Control.SetFocus;
  end
  else if CanFocus then
    SetFocus;
end;

{ VCL's FindNext: the next control of the live panel in tab order that can take the focus.
  AWrap is 1 (or -1) when the search went past the last (first) control. nil when the panel
  has none. }
function TTyCustomDBCtrlGrid.FindNextTemplate(AStart: TWinControl; AForward: Boolean;
  out AWrap: Integer): TWinControl;
var
  List: TFPList;
  I, Start: Integer;
  Found: Boolean;
begin
  Result := nil;
  AWrap := 0;
  List := TFPList.Create;
  try
    FPanel.GetTabOrderList(List);
    if List.Count = 0 then Exit;
    Start := List.IndexOf(AStart);
    if Start < 0 then
      if AForward then Start := List.Count - 1 else Start := 0;
    I := Start;
    repeat
      if AForward then
      begin
        Inc(I);
        if I = List.Count then I := 0;
      end
      else
      begin
        if I = 0 then I := List.Count;
        Dec(I);
      end;
      Found := TWinControl(List[I]).CanFocus and TWinControl(List[I]).TabStop;
    until Found or (I = Start);
    if not Found then Exit;
    Result := TWinControl(List[I]);
    if AStart <> nil then
      if AForward then
      begin
        if I <= Start then AWrap := 1;
      end
      else if I >= Start then
        AWrap := -1;
  finally
    List.Free;
  end;
end;

procedure TTyCustomDBCtrlGrid.SelectNextTemplate(AForward: Boolean);
var
  Form: TCustomForm;
  Active, Control: TWinControl;
  Wrap: Integer;
begin
  Form := GetParentForm(Self);
  if Form = nil then Exit;
  Active := Form.ActiveControl;
  if not IsTemplateControl(Active) then Exit;
  Control := FindNextTemplate(Active, AForward, Wrap);
  if Control = nil then Exit;
  if Wrap <> 0 then
    try
      ScrollRecord(Wrap);
    except
      if Active.CanFocus then Active.SetFocus;
      raise;
    end;
  if not Control.CanFocus then Control := FindNextTemplate(Control, AForward, Wrap);
  if (Control <> nil) and Control.CanFocus then Control.SetFocus;
end;

{ VCL's Scroll for a Tab past either end: the edit is posted first; past the last record a new
  one is appended when AllowInsert lets it. }
procedure TTyCustomDBCtrlGrid.ScrollRecord(AInc: Integer);
var
  Data: TDataSet;
begin
  Data := FDataLink.DataSet;
  if Data.State = dsInsert then
  begin
    Data.UpdateRecord;
    if Data.Modified then Data.Post
    else if (AInc < 0) or not Data.EOF then MoveBy(AInc);
  end
  else
  begin
    Data.CheckBrowseMode;
    Data.MoveBy(AInc);
    if (AInc = 1) and Data.EOF and FAllowInsert and Data.CanModify then Data.Append;
  end;
end;

function TTyCustomDBCtrlGrid.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint): Boolean;
var
  Step: Integer;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
  if Result or FPaintingPanels or (PanelCount = 0) or (WheelDelta = 0) then Exit;
  Step := Max(1, Abs(WheelDelta) div 120);
  if WheelDelta > 0 then Step := -Step;
  MoveBy(Step);
  Result := True;
end;

initialization
  RegisterClass(TTyDBCtrlGrid);
  TyTryRegisterTypeKeyParent('TyDBCtrlGrid', 'TyPanel');
  TyTryRegisterTypeKeyParent('TyDBCtrlGridPanel', 'TyPanel');
end.
