unit test.treeview.vcl;
{ TTyTreeView in the VCL-replacement batch (#415, #416): what a VCL application's tree does
  that this one did not.

    TTreeStateImageTest        #415  StateImages + StateIndex, the slot, the click
    (more suites below, one per #416 item)

  Most trees here are item-mode trees on an inline theme (white ground, black text, a blue
  selection), 20 px rows at 96 PPI, no root lines, so that where something is drawn can be
  read off pixels and the hit test. }
{$mode objfpc}{$H+}
interface

uses
  Classes, SysUtils, Types, Math, Graphics, Controls, Forms, LCLType, LCLIntf, LMessages, ImgList,
  ComCtrls,
  fpcunit, testregistry,
  BGRABitmap, BGRABitmapTypes,
  tyControls.Types, tyControls.Painter, tyControls.Controller, tyControls.Columns,
  tyControls.TreeView, tyControls.ImageCollection, tyControls.IconFont, tyControls.Edit,
  test.designregistry;   { the design source's property-editor registrations }

type
  { Opens what the tests drive: the mouse, the keys and the paint. }
  TTvVclAccess = class(TTyTreeView)
  private
    function  GetEditor: TTyEdit;
  protected
    procedure DoGetText(Node: PTyTreeNode; var AText: string); override;
  public
    Invalidations: Integer;
    TextsAsked: Integer;                  { for the paint, a hint, a width: all of them }
    procedure Invalidate; override;
    procedure XMouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure XMouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure XMouseMove(Shift: TShiftState; X, Y: Integer);
    procedure XMouseLeave;
    procedure XDblClick;
    procedure XKeyDown(AKey: Word; Shift: TShiftState);
    function  XRender: TBGRABitmap;
    function  XRenderAt(APPI: Integer): TBGRABitmap;
    procedure XPaint(ACanvas: TCanvas);
    procedure XDragState(ASource, ATarget: PTyTreeNode; AMode: TTyTreeDropMode);
    function  XSelectionWalks: Cardinal;
    property  Editor: TTyEdit read GetEditor;
    function  XNodeStyle: TTyStyleSet;   { a plain row's }
    function  XTextWidth(const AText: string): Integer;   { in a plain row, at 96 PPI }
  end;

  { The tree, its theme and the pixel / hit-test readers every suite here uses. }
  TTreeVclTestBase = class(TTestCase)
  protected
    FCtl: TTyStyleController;
    FTree: TTvVclAccess;
    FRed, FStates: TImageList;   { Images: red at 0; StateImages: blue at 0, green at 1 }
    FSame: string;
    procedure SetUp; override;
    procedure TearDown; override;
    function  MakeList(const AColours: array of TColor): TImageList;
    function  MakeListOf(const AColours: array of TColor; ASize: Integer): TImageList;
    { the y through the middle of Node's row }
    function  MidY(ANode: PTyTreeNode): Integer;
    { the first / last x on Node's row the hit test calls APart; -1 when none does }
    function  FirstX(APart: TTyTreeHitPart; ANode: PTyTreeNode): Integer;
    function  LastX(APart: TTyTreeHitPart; ANode: PTyTreeNode): Integer;
    { how many pixels of AR are within 40 of the colour }
    function  CountColour(ABmp: TBGRABitmap; const AR: TRect; R, G, B: Byte): Integer;
    { the node of item I }
    function  N(I: Integer): PTyTreeNode;
    { the node of the item captioned AText }
    function  ItemNode(const AText: string): PTyTreeNode;
    { a virtual tree of ARows rows that has AText, FSame from then on, in every column: an item
      has its text in the main one only (#813) }
    procedure EveryCellSays(const AText: string; ARows: Integer);
    procedure SayTheSame(Sender: TTyCustomTreeView; Node: PTyTreeNode; var Text: string);
  end;

  TTreeStateImageTest = class(TTreeVclTestBase)
  private
    FClicked: PTyTreeNode;
    FClicks: Integer;
    FAskState: Integer;
    procedure StateClicked(Sender: TTyCustomTreeView; Node: PTyTreeNode);
    procedure StateFromEvent(Sender: TTyCustomTreeView; Node: PTyTreeNode;
      Kind: TTyVTImageKind; Column: Integer; var Ghosted: Boolean; var ImageIndex: Integer);
    procedure VirtualText(Sender: TTyCustomTreeView; Node: PTyTreeNode; var Text: string);
  published
    procedure TestTheWalkPutsItBetweenTheCheckBoxAndTheImage;
    procedure TestMirroredTheWalkReflectsIt;
    procedure TestANodeWithoutOneHasNoSlot;
    procedure TestItIsDrawnInItsSlotLeftOfTheImage;
    procedure TestTheHitTestFindsItWhereItIsDrawn;
    procedure TestAClickFiresOnStateIconClickAndKeepsTheSelection;
    procedure TestUnhandledAClickSelectsTheNode;
    procedure TestADoubleClickThereDoesNotExpand;
    procedure TestTheVirtualModeKeepsItOnTheNodeAndTheEventDecides;
    procedure TestTheItemKeepsItByName;
    procedure TestAGlyphTakesTheRowsInk;
    procedure TestTheScrollWidthCountsIt;
    procedure TestAnItemKnowsItsTree;
    procedure TestStateIndexAndStateNameHavePicturePickers;
  end;

  { #706: node icons wider than the indent. }
  TTreeWideIconTest = class(TTreeVclTestBase)
  private
    FList: TImageList;
    function  SizedList(AW, AH: Integer): TImageList;
    procedure UseIcons(AW, AH: Integer);
    procedure Span(ABmp: TBGRABitmap; const AR: TRect; AInk: Boolean; out AFirst, ALast: Integer);
    procedure CheckCaptionClearOfIcon(const AWhat: string; AIconW: Integer);
    procedure DrawDefault(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect);
    procedure FirstImage(Sender: TTyCustomTreeView; Node: PTyTreeNode; Kind: TTyVTImageKind;
      Column: Integer; var Ghosted: Boolean; var ImageIndex: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheCaptionStartsRightOfTheIcon;
    procedure TestInAColumnTreeToo;
    procedure TestAnIconThatFitsLeavesEverythingWhereItWas;
    procedure TestMirroredWithAStateImageAndACheckBoxAt150;
    procedure TestTheEditorAndTheDropMarkFollowTheCaption;
    procedure TestTheScrollWidthCountsTheIcon;
    procedure TestAnIconThatIsNotSquareStaysInItsPlace;
    procedure TestDefaultDrawCellDrawsTheSame;
    procedure TestDefaultDrawCellDrawsEveryColumnTheSame;
  end;

  TTreeBeforeCellPaintTest = class(TTreeVclTestBase)
  private
    FCalls: Integer;
    FProbeCol: Integer;          { the column the handlers act on; -2 = every one }
    FKeepCol: Integer;           { the column whose handler sets DefaultDraw := False }
    FSeenRect: TRect;
    FSeenNode: PTyTreeNode;
    FSeenState: array of TOwnerDrawState;
    procedure Backdrop(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState; var DefaultDraw: Boolean);
    procedure Nothing(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState; var DefaultDraw: Boolean);
    procedure Square(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState; var DefaultDraw: Boolean);
    procedure DefaultThenDot(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect);
    procedure BlackFill(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState; var DefaultDraw: Boolean);
    procedure DefaultInside(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState; var DefaultDraw: Boolean);
    procedure SmallMark(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState; var DefaultDraw: Boolean);
    procedure ColumnText(Sender: TTyCustomTreeView; Node: PTyTreeNode; Column: Integer;
      TextType: TTyVSTTextType; var CellText: string);
    procedure MakeColumns;
  published
    procedure TestTheBackdropIsUnderTheText;
    procedure TestAFullRowSelectionIsOverTheBackdrop;
    procedure TestTheCaptionHighlightIsOverTheBackdrop;
    procedure TestDefaultDrawFalseLeavesTheCellToTheHandler;
    procedure TestTheCanvasIsAddressedByTheCellRect;
    procedure TestAStateSaysHowTheRowIsDrawn;
    procedure TestAHandlerThatPaintsNothingChangesNothing;
    procedure TestDefaultDrawCellPaintsTheCaptionForAnOwnerDrawHandler;
    procedure TestABlackBackdropReachesTheScreen;
    procedure TestBlackTextDrawnInTheHandlerKeepsItsCore;
    procedure TestATranslucentGroundStaysTranslucentAroundAMark;
  end;

  TTreeNodeHintTest = class(TTreeVclTestBase)
  private
    FAsked: Integer;
    FSeed: string;
    procedure HintPerCell(Sender: TTyCustomTreeView; Node: PTyTreeNode; Column: Integer;
      var HintText: string);
    procedure ColumnText(Sender: TTyCustomTreeView; Node: PTyTreeNode; Column: Integer;
      TextType: TTyVSTTextType; var CellText: string);
    procedure AskHint(X, Y: Integer; out AText: string; out ARect: TRect);
  published
    procedure TestAnItemsHintIsItsNodesHint;
    procedure TestOnGetHintAnswersPerNodeAndColumn;
    procedure TestTheEventIsSeededWithTheItemsHint;
    procedure TestWithoutNodeHintsTheHintIsAsBefore;
    procedure TestOffTheNodesTheTreesOwnHint;
    procedure TestTheItemsHintIsCopiedWithIt;
    procedure TestRowsWithoutAHintShareOneRect;
    procedure TestTheHeaderBandIsOneRect;
    procedure TestThePaddingIsOneRectPerSide;
  end;

  TTreeSaveLoadTest = class(TTreeVclTestBase)
  private
    FVirtualKids: Boolean;
    procedure VirtualText(Sender: TTyCustomTreeView; Node: PTyTreeNode; var Text: string);
    procedure VirtualInit(Sender: TTyCustomTreeView; ParentNode, Node: PTyTreeNode;
      var InitStates: TTyNodeInitStates);
    procedure VirtualKids(Sender: TTyCustomTreeView; Node: PTyTreeNode; var ChildCount: Cardinal);
    function  Saved: RawByteString;
    procedure Load(const ABytes: RawByteString);
    procedure CheckRoundTrip(const AName: string; const ABytes: RawByteString);
  published
    procedure TestSaveWritesOneTabPerLevel;
    procedure TestLoadBuildsTheTree;
    procedure TestLoadThenSaveIsTheSameFile;
    procedure TestUTF16IsReadAsTextAndWrittenBack;
    procedure TestLeadingSpacesAreCaption;
    procedure TestABadIndentRaisesAndLeavesTheTree;
    procedure TestAnEmptyFileEmptiesTheTree;
    procedure TestTheVirtualModeSavesItsNodes;
    procedure TestATreeWithTextEventsDoesNotLoad;
    procedure TestTheFileVersionsAgree;
  end;

  TTreeSortTypeTest = class(TTreeVclTestBase)
  private
    FCompares: Integer;
    procedure DataText(Sender: TTyCustomTreeView; Node: PTyTreeNode; var Text: string);
    procedure FreeData(Sender: TTyCustomTreeView; Node: PTyTreeNode);
    procedure ByData(Sender: TTyCustomTreeView; Node1, Node2: PTyTreeNode; Column: Integer;
      var CompareResult: Integer);
    procedure CountingByText(Sender: TTyCustomTreeView; Node1, Node2: PTyTreeNode;
      Column: Integer; var CompareResult: Integer);
    procedure ByLengthInColumn1(Sender: TTyCustomTreeView; Node1, Node2: PTyTreeNode;
      Column: Integer; var CompareResult: Integer);
    { the captions of AParent's children (nil: the top level), in order, comma-joined }
    function  Order(AParent: PTyTreeNode): string;
    function  ItemOrder: string;
    function  AddVirtual(AParent: PTyTreeNode; const AText: string): PTyTreeNode;
    procedure MakeItems;
  published
    procedure TestSettingItSortsEveryLevel;
    procedure TestAnItemAddedLaterTakesItsPlace;
    procedure TestARenamedItemMoves;
    procedure TestStNoneKeepsTheOrderGiven;
    procedure TestStDataSortsByTheHandlerAndOnData;
    procedure TestTheVirtualModeSortsBeforeItIsLookedAt;
    procedure TestTheHeadersOrderStands;
    procedure TestADroppedNodeGoesToItsPlace;
    procedure TestOnlyAChangedSortKeySortsAgain;
  end;

  { A multi-select item tree -- A (A1, A2), B, C -- clicked by caption. }
  TTreeMultiSelectBase = class(TTreeVclTestBase)
  protected
    FChanges: Integer;
    procedure SelChanged(Sender: TObject);
    procedure MakeTree(AExpand: Boolean);
    function  Item(const AText: string): PTyTreeNode;
    procedure Click(const AText: string; AShift: TShiftState);
    function  Selection: string;
  end;

  TTreeMultiSelectStyleTest = class(TTreeMultiSelectBase)
  published
    procedure TestTheDefaultIsCtrlShiftAndOnScreen;
    procedure TestWithoutControlSelectCtrlIsAPlainClick;
    procedure TestWithoutShiftSelectShiftIsAPlainClick;
    procedure TestVisibleOnlyDecidesWhetherARangeGoesIntoBranches;
    procedure TestSiblingOnlyKeepsARangeToTheTargetsSiblings;
    procedure TestSiblingOnlyCtrlClickLetsTheOthersGo;
    procedure TestTurningSiblingOnlyOnTrimsTheSelection;
    procedure TestARangeIntoBranchesLeavesHiddenNodesOut;
  end;

  TNodes = array[0..4] of PTyTreeNode;

  { #705: several nodes selected from code. FLog: the events since it was cleared, in order. }
  TTreeSelectFromCodeTest = class(TTreeMultiSelectBase)
  private
    FLog: string;
    FRefused: Integer;       { how often RefuseChange was asked }
    procedure LogChange(Sender: TTyCustomTreeView; Node: PTyTreeNode);
    procedure LogFocus(Sender: TTyCustomTreeView; Node: PTyTreeNode);
    procedure LogChanging(Sender: TTyCustomTreeView; Node: PTyTreeNode; var Allowed: Boolean);
    procedure RefuseChange(Sender: TTyCustomTreeView; Node: PTyTreeNode; var Allowed: Boolean);
    procedure LogSel(Sender: TObject);
    procedure VirtualText(Sender: TTyCustomTreeView; Node: PTyTreeNode; var Text: string);
    { a virtual tree of five nodes, whose node 3 is selected as it is made; the nodes }
    procedure MadeSelected(Sender: TTyCustomTreeView; ParentNode, Node: PTyTreeNode;
      var InitStates: TTyNodeInitStates);
    procedure MakeVirtual(AMulti: Boolean; out A: TNodes);
    procedure MakeLogged(AExpand, AMulti: Boolean);
    procedure Forget;
    { the events since Forget, and that the tree repainted just when there were any }
    procedure CheckLog(const AWhat, AExpected: string);
  published
    procedure TestAddToSelectionIsACtrlClick;
    procedure TestSelectNodesMakesExactlyTheseTheSelection;
    procedure TestTheSameSelectionMovesTheFocusOnly;
    procedure TestAVetoKeepsTheFocus;
    procedure TestWhatTheMouseCannotReachIsSkipped;
    procedure TestANodeOfACollapsedBranch;
    procedure TestWithoutMultiSelectOneNodeAtMost;
    procedure TestNoNodesClearsTheSelection;
    procedure TestSiblingOnly;
    procedure TestInAnUpdateBatch;
    procedure TestInTheVirtualMode;
    procedure TestNodeSelectedKeepsItsMeaning;
    { #724: one node in the place of a multi-selection }
    procedure TestNodeSelectedLeavesThatNodeAlone;
    procedure TestNodeSelectedOfTheOnlyOneIsNoChange;
    procedure TestNodeSelectedRefusedReleasesNothing;
    procedure TestFocusingANodeLeavesItAlone;
    procedure TestSelectedLeavesThatNodeAlone;
    procedure TestANodeMadeSelectedJoinsTheOthers;
    procedure TestANodeMadeSelectedIsNoStrangerAmongSiblings;
    procedure TestInASingleSelectTreeItTakesThePlace;
    procedure TestOneAfterTheOtherWalksTheTreeOnce;
  end;

  { A tree with columns, and what the paint shows of one of them. }
  TTreeInkBase = class(TTreeVclTestBase)
  protected
    procedure Columns(const AWidths: array of Integer);
    { the dark pixels of column ACol, its header section too, with the column AW wide: fewer,
      or others, when a text of it is cut }
    function  Ink(ACol, AW: Integer): Integer;
  end;

  { #718: a column fitted to its content. Whether a width is the right one is read off the
    paint: at it every text is whole, and one pixel narrower the widest is cut. }
  TTreeAutoFitTest = class(TTreeInkBase)
  private
    FAsked: Integer;             { how many texts the tree asked for }
    FMade: Integer;              { how many nodes it made }
    FFar: Integer;               { the highest row asked for }
    FResized, FClicks: Integer;
    FBold: Boolean;
    procedure TextOf(Sender: TTyCustomTreeView; Node: PTyTreeNode; Column: Integer;
      TextType: TTyVSTTextType; var CellText: string);
    procedure ManyText(Sender: TTyCustomTreeView; Node: PTyTreeNode; Column: Integer;
      TextType: TTyVSTTextType; var CellText: string);
    procedure InitOpen(Sender: TTyCustomTreeView; ParentNode, Node: PTyTreeNode;
      var InitStates: TTyNodeInitStates);
    procedure InitAllOpen(Sender: TTyCustomTreeView; ParentNode, Node: PTyTreeNode;
      var InitStates: TTyNodeInitStates);
    procedure ManyKids(Sender: TTyCustomTreeView; Node: PTyTreeNode; var ChildCount: Cardinal);
    procedure TwoKids(Sender: TTyCustomTreeView; Node: PTyTreeNode; var ChildCount: Cardinal);
    procedure BoldSecond(Sender: TTyCustomTreeView; const TargetCanvas: TCanvas;
      Node: PTyTreeNode; Column: Integer; TextType: TTyVSTTextType);
    procedure Resized(Sender: TTyCustomTreeView; Column: Integer);
    procedure HeaderClicked(Sender: TTyCustomTreeView; Column: Integer);
    { ACol's width is the narrowest at which nothing of it is cut }
    procedure CheckFits(const AWhat: string; ACol: Integer);
    { a double click on the line at the end of column ACol }
    procedure DoubleClickLine(ACol: Integer);
  published
    procedure TestAColumnIsAsWideAsItsWidestText;
    procedure TestTheMainColumnCountsWhatIsBeforeTheText;
    procedure TestMirroredItIsAsWide;
    procedure TestAt150;
    procedure TestOnARetinaWindow;
    procedure TestOnlyTheRowsThatShow;
    procedure TestTheTitleItsImageAndTheSortMark;
    procedure TestATitleInAFontOfItsOwn;
    procedure TestTheColumnsLimitsHold;
    procedure TestARowInAFontOfItsOwn;
    procedure TestATextOfSeveralLines;
    procedure TestItemsAddedInABatchCount;
    procedure TestAVirtualTreeIsAskedForEveryRowOfAFew;
    procedure TestAVirtualTreeWithManyRowsIsAskedForThoseInView;
    procedure TestRowsThatOpenAsTheyAreMadeCountToo;
    procedure TestAsManyItemsAsTheLimit;
    procedure TestADoubleClickOnTheLineFits;
    procedure TestWithoutTheOptionItDoesNot;
    procedure TestTheOptionIsOffUntilItIsSet;
    procedure TestNoSuchColumn;
  end;

  { #719: which cells are cut off, and their text as the hint. }
  TTreeCutTextTest = class(TTreeInkBase)
  private
    FAsked: Integer;
    FHintFor: Integer;       { the column OnGetHint has a hint for; -1 none }
    FTexts, FFonts: Integer; { how often the tree asked for a text and for its font }
    FHideAfter: Integer;     { how long the hint asked for last is to stay, ms }
    FWide: string;           { column 1's text }
    procedure TextOf(Sender: TTyCustomTreeView; Node: PTyTreeNode; Column: Integer;
      TextType: TTyVSTTextType; var CellText: string);
    procedure BiggerFirst(Sender: TTyCustomTreeView; const TargetCanvas: TCanvas;
      Node: PTyTreeNode; Column: Integer; TextType: TTyVSTTextType);
    procedure InitData(Sender: TTyCustomTreeView; ParentNode, Node: PTyTreeNode;
      var InitStates: TTyNodeInitStates);
    procedure DataText(Sender: TTyCustomTreeView; Node: PTyTreeNode; var Text: string);
    procedure HintOf(Sender: TTyCustomTreeView; Node: PTyTreeNode; Column: Integer;
      var HintText: string);
    { CM_HINTSHOW as LCL sends it }
    procedure AskHint(X, Y: Integer; out AText: string; out ARect: TRect);
    { ACol of the only row is cut exactly at the widths at which the paint cuts it }
    procedure CheckAgrees(const AWhat: string; ACol: Integer);
    procedure CheckRect(const AWhat: string; const AExpected, AGot: TRect);
    { ShowHint as LCL has it, which is not always as the application set it }
    function  LclShowHint: Boolean;
    { a virtual tree of three rows, a cut cell in column 1 and a pointer to put on it }
    procedure CutTree;
    procedure Hover(ACol: Integer);
    procedure CountedText(Sender: TTyCustomTreeView; Node: PTyTreeNode; Column: Integer;
      TextType: TTyVSTTextType; var CellText: string);
    procedure CountedFont(Sender: TTyCustomTreeView; const TargetCanvas: TCanvas;
      Node: PTyTreeNode; Column: Integer; TextType: TTyVSTTextType);
    { the pointer has the cell under it measured again: whether it did, and that it is
      remembered from then on }
    procedure CheckMeasuredAgain(const AWhat: string);
    function  Written: string;
  published
    procedure TestItAgreesWithThePaint;
    procedure TestItAgreesWithThePaintInAnotherColumn;
    procedure TestItAgreesWithThePaintAt150AndMirrored;
    procedure TestTheViewDoesNotCutACell;
    procedure TestWithoutColumnsTheViewDoes;
    procedure TestWithoutColumnsMirrored;
    procedure TestAVirtualRowIsMadeFirst;
    procedure TestTextsThatAreNotDrawn;
    procedure TestACutCellShowsItsTextAsTheHint;
    procedure TestAHintOfTheNodesOwnWins;
    procedure TestTheRectOfTheTreesHintEndsAtACutCell;
    procedure TestRightOfTheColumnsThereIsNoCell;
    procedure TestTheHintStaysAsLongAsItsTextTakes;
    procedure TestItWorksWithShowHintOff;
    procedure TestShowHintReadsAsTheApplicationSetIt;
    procedure TestWhatTheApplicationSetsMeanwhileStays;
    procedure TestTheParentsShowHintIsFollowedMeanwhile;
    procedure TestTheOptionTakenOffWhileACutCellShows;
    procedure TestACellIsMeasuredOnceWhileThePointerIsOnIt;
    procedure TestWhatChangesTheCellHasItMeasuredAgain;
    procedure TestTheOptionIsStored;
  end;

  { #747: a tree without columns that reads from right to left moves with its horizontal
    bar. }
  TTreeMirroredScrollTest = class(TTreeVclTestBase)
  private
    procedure DrawRow(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect);
    procedure NotTheTrees(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState;
      var DefaultDraw: Boolean);
    function  Shot: TBGRABitmap;
    { every pixel of the view, and what is hit there, at several offsets: what the same tree
      has at that place of its content when it is wide enough to show all of it }
    procedure CheckTheViewIsAWindow(const AWhat: string);
    { do the two pictures have the same row of ANode? }
    function  SameRow(A, B: TBGRABitmap; ANode: PTyTreeNode): Boolean;
  protected
    procedure SetUp; override;
  published
    procedure TestTheViewIsAWindowOnTheContent;
    procedure TestWithDefaultDrawCellToo;
    procedure TestAtRestALongCaptionIsDrawnAsItWas;
    procedure TestTheBarStartsAtTheRight;
    procedure TestTheExpanderIsClickedWhereItHasGone;
    procedure TestTheRectsMoveWithIt;
    procedure TestTheEditorMovesWithItAndStaysInTheView;
    procedure TestTheDropMarkStartsAtTheCaption;
    procedure TestLeftToRightIsAsItWas;
  end;

  { #748: the range of the horizontal bar once the widest row is no longer that wide. }
  TTreeRangeTest = class(TTreeVclTestBase)
  private
    FTexts: TStringList;       { a virtual tree's, by the index of the root }
    FByRoom: Integer;          { RoomText: 0 a long or a short form, 1 cut to DisplayRect }
    FTenW: Integer;            { how wide ten 'w' are }
    procedure TextOf(Sender: TTyCustomTreeView; Node: PTyTreeNode; var Text: string);
    procedure HigherRow(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      var ANodeHeight: Integer);
    procedure InitOpen(Sender: TTyCustomTreeView; ParentNode, Node: PTyTreeNode;
      var InitStates: TTyNodeInitStates);
    procedure OneChild(Sender: TTyCustomTreeView; Node: PTyTreeNode; var ChildCount: Cardinal);
    procedure RoomText(Sender: TTyCustomTreeView; Node: PTyTreeNode; var Text: string);
    procedure SetTextByRoom(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState;
      var DefaultDraw: Boolean);
    procedure EmptyIt(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState;
      var DefaultDraw: Boolean);
    procedure SetTextByRoomAfter(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect);
    procedure EmptyItAfter(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect);
    procedure NothingAfter(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
      Column: Integer; const ACellRect: TRect);
    procedure LoadingText(Sender: TTyCustomTreeView; Node: PTyTreeNode; var Text: string);
    { the pointer rests at height Y, on a row or on the horizontal bar when that is there: how
      many paints until neither changes; 40 = there is no end }
    function  PointerPaints(Y: Integer): Integer;
    { paints until none asks for another, as a window does: how many; 20 = there is no end }
    function  PaintsToSettle: Integer;
    { both bars as '--', 'H-', '-V' or 'HV' }
    function  Bars: string;
    procedure Paint;
    { the range a layout from scratch comes to }
    function  Fresh: Integer;
    { AShort short items, then the wide one }
    procedure Fill(AShort: Integer);
    procedure FillVirtual(ACount: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAShorterCaptionNarrowsIt;
    procedure TestTheOffsetStaysWhereItFits;
    procedure TestTheOffsetIsHeldToTheNewRange;
    procedure TestWithoutTheBarTheRowsGoDown;
    procedure TestWithoutEitherBarTheRowsGoToTheSide;
    procedure TestTheWidestRowOutOfViewIsShortened;
    procedure TestAChangeOutOfViewThatNarrowsNothing;
    procedure TestASlotOutOfViewComesAndGoes;
    procedure TestARowMadeByThePaintKeepsIt;
    procedure TestAnItemRowMadeByThePaintKeepsIt;
    procedure TestATextThatDependsOnTheRoomSettles;
    procedure TestSuchATextDoesNotMakeTheBarsComeAndGo;
    procedure TestAnItemSetByTheRoomSettles;
    procedure TestWhatThePaintShortensNarrowsNothing;
    procedure TestTheBarUnderThePointerSettles;
    procedure TestAVirtualTreeNarrowsWithANewLayout;
    procedure TestALoadingTextNarrowsWithANewLayout;
    procedure TestARowLitWideLeavesTheRangeWide;
    procedure TestAnotherRowChangesNothing;
    procedure TestOneOfTwoAsWideIsShortened;
    procedure TestAnEmptyCaptionCountsAsNothing;
    procedure TestAnotherRowGrowsMeanwhile;
    procedure TestInsideAnUpdate;
    procedure TestAPartOfTheViewDecidesNothing;
    procedure TestScrollingAloneKeepsIt;
    procedure TestTheRowTheWidestWasIsGone;
    procedure TestAnOpenEditorGoesWithTheView;
    procedure TestInColumnsTheColumnsDecide;
    procedure TestChangingEveryCaptionAsksForOneRowMore;
  end;

implementation

const
  THEME_CSS =
    'TyTreeView { background: #FFFFFF; border-width: 0px; padding: 0px; } ' +
    'TyTreeNode { background: none; color: #000000; } ' +
    'TyTreeNode:selected { background: #3B82F6; color: #FFFFFF; }';
  ICON = 16;

{ ── access ────────────────────────────────────────────────────────────────── }

procedure TTvVclAccess.XMouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  MouseDown(Button, Shift, X, Y);
end;

procedure TTvVclAccess.XMouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  MouseUp(Button, Shift, X, Y);
end;

procedure TTvVclAccess.XMouseMove(Shift: TShiftState; X, Y: Integer);
begin
  MouseMove(Shift, X, Y);
end;

procedure TTvVclAccess.XMouseLeave;
begin
  MouseLeave;
end;

procedure TTvVclAccess.XDblClick;
begin
  DblClick;
end;

procedure TTvVclAccess.XKeyDown(AKey: Word; Shift: TShiftState);
begin
  KeyDown(AKey, Shift);
end;

procedure TTvVclAccess.DoGetText(Node: PTyTreeNode; var AText: string);
begin
  Inc(TextsAsked);
  inherited DoGetText(Node, AText);
end;

procedure TTvVclAccess.Invalidate;
begin
  Inc(Invalidations);
  inherited Invalidate;
end;

function TTvVclAccess.GetEditor: TTyEdit;
begin
  Result := InlineEditor;
end;

function TTvVclAccess.XSelectionWalks: Cardinal;
begin
  Result := SelectionWalks;
end;

procedure TTvVclAccess.XDragState(ASource, ATarget: PTyTreeNode; AMode: TTyTreeDropMode);
begin
  SetActiveDragState(ASource, ATarget, AMode);
end;

function TTvVclAccess.XNodeStyle: TTyStyleSet;
begin
  Result := PartStyle('TyTreeNode', '', []);
end;

function TTvVclAccess.XTextWidth(const AText: string): Integer;
var
  bmp: TBGRABitmap;
  st: TTyStyleSet;
begin
  st := XNodeStyle;
  bmp := TBGRABitmap.Create(1, 1);
  try
    TyConfigureTextFont(bmp, st.FontName, ResolveFontSize(st), st.FontWeight, 96);
    Result := bmp.TextSize(AText).cx;
  finally
    bmp.Free;
  end;
end;

function TTvVclAccess.XRender: TBGRABitmap;
begin
  Result := XRenderAt(96);
end;

procedure TTvVclAccess.XPaint(ACanvas: TCanvas);
begin
  RenderTo(ACanvas, Rect(0, 0, Width, Height), 96);
end;

function TTvVclAccess.XRenderAt(APPI: Integer): TBGRABitmap;
var
  b: TBitmap;
begin
  b := TBitmap.Create;
  try
    b.PixelFormat := pf32bit;
    b.SetSize(Width, Height);
    b.Canvas.Brush.Color := clWhite;
    b.Canvas.FillRect(0, 0, Width, Height);
    RenderTo(b.Canvas, Rect(0, 0, Width, Height), APPI);
    Result := TBGRABitmap.Create(Width, Height);
    Result.Assign(b);
  finally
    b.Free;
  end;
end;

{ ── base ──────────────────────────────────────────────────────────────────── }

function TTreeVclTestBase.MakeList(const AColours: array of TColor): TImageList;
begin
  Result := MakeListOf(AColours, ICON);
end;

function TTreeVclTestBase.MakeListOf(const AColours: array of TColor; ASize: Integer): TImageList;
var
  b: TBitmap;
  i: Integer;
begin
  Result := TImageList.Create(nil);
  Result.Width := ASize;
  Result.Height := ASize;
  for i := 0 to High(AColours) do
  begin
    b := TBitmap.Create;
    try
      b.PixelFormat := pf24bit;
      b.SetSize(ASize, ASize);
      b.Canvas.Brush.Color := AColours[i];
      b.Canvas.FillRect(0, 0, ASize, ASize);
      Result.Add(b, nil);
    finally
      b.Free;
    end;
  end;
end;

procedure TTreeVclTestBase.SetUp;
begin
  FCtl := TTyStyleController.Create(nil);
  FCtl.LoadThemeCss(THEME_CSS);
  FRed := MakeList([RGBToColor(255, 0, 0)]);
  FStates := MakeList([RGBToColor(0, 0, 255), RGBToColor(0, 160, 0)]);
  FTree := TTvVclAccess.Create(nil);
  FTree.Controller := FCtl;
  FTree.Font.PixelsPerInch := 96;
  FTree.DefaultNodeHeight := 20;
  FTree.SetBounds(0, 0, 300, 200);
  FTree.ShowRoot := False;
  FTree.ShowTreeLines := False;
  FTree.StyleOverride := '--treeview-margin: 0px';
end;

procedure TTreeVclTestBase.TearDown;
begin
  FreeAndNil(FTree);
  FreeAndNil(FStates);
  FreeAndNil(FRed);
  FreeAndNil(FCtl);
end;

procedure TTreeVclTestBase.SayTheSame(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  var Text: string);
begin
  Text := FSame;
end;

procedure TTreeVclTestBase.EveryCellSays(const AText: string; ARows: Integer);
begin
  FTree.Items.Clear;
  FSame := AText;
  FTree.OnGetText := @SayTheSame;
  FTree.RootNodeCount := ARows;
end;

function TTreeVclTestBase.N(I: Integer): PTyTreeNode;
begin
  Result := FTree.Items[I].Node;
end;

function TTreeVclTestBase.ItemNode(const AText: string): PTyTreeNode;
var
  i: Integer;
begin
  for i := 0 to FTree.Items.Count - 1 do
    if FTree.Items[i].Text = AText then Exit(FTree.Items[i].Node);
  Result := nil;
end;

function TTreeVclTestBase.MidY(ANode: PTyTreeNode): Integer;
var
  r: TRect;
begin
  AssertTrue('precondition: the node is on screen', FTree.GetCellRect(ANode, -1, r));
  Result := (r.Top + r.Bottom) div 2;
end;

function TTreeVclTestBase.FirstX(APart: TTyTreeHitPart; ANode: PTyTreeNode): Integer;
var
  x, y: Integer;
  part: TTyTreeHitPart;
begin
  y := MidY(ANode);
  for x := 0 to FTree.Width - 1 do
    if (FTree.GetNodeAtPoint(x, y, part) = ANode) and (part = APart) then Exit(x);
  Result := -1;
end;

function TTreeVclTestBase.LastX(APart: TTyTreeHitPart; ANode: PTyTreeNode): Integer;
var
  x, y: Integer;
  part: TTyTreeHitPart;
begin
  y := MidY(ANode);
  for x := FTree.Width - 1 downto 0 do
    if (FTree.GetNodeAtPoint(x, y, part) = ANode) and (part = APart) then Exit(x);
  Result := -1;
end;

function TTreeVclTestBase.CountColour(ABmp: TBGRABitmap; const AR: TRect; R, G, B: Byte): Integer;
var
  x, y: Integer;
  p: TBGRAPixel;
begin
  Result := 0;
  for y := Max(0, AR.Top) to Min(ABmp.Height, AR.Bottom) - 1 do
    for x := Max(0, AR.Left) to Min(ABmp.Width, AR.Right) - 1 do
    begin
      p := ABmp.GetPixel(x, y);
      if (Abs(p.red - R) < 40) and (Abs(p.green - G) < 40) and (Abs(p.blue - B) < 40) then
        Inc(Result);
    end;
end;

{ ── #415 state images ─────────────────────────────────────────────────────── }

procedure TTreeStateImageTest.StateClicked(Sender: TTyCustomTreeView; Node: PTyTreeNode);
begin
  Inc(FClicks);
  FClicked := Node;
end;

procedure TTreeStateImageTest.StateFromEvent(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  Kind: TTyVTImageKind; Column: Integer; var Ghosted: Boolean; var ImageIndex: Integer);
begin
  if Kind <> ikState then Exit;
  Inc(FAskState);
  { node 1 answers from the event; the others keep what StateIndex[] seeded }
  if Node^.Index = 1 then ImageIndex := 1;
end;

procedure TTreeStateImageTest.VirtualText(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  var Text: string);
begin
  Text := 'Node' + IntToStr(Node^.Index);
end;

{ Breaks when the state slot is not walked (the image and the caption stay where they were),
  when it is not between the check box and the image, or when the icon gap after it is lost
  -- the state icon would then touch the node's own. }
procedure TTreeStateImageTest.TestTheWalkPutsItBetweenTheCheckBoxAndTheImage;
var
  s: TTyTreeCaptionSlots;
begin
  s := TyTreeCaptionSlots(10, 210, 96, 16, 0, 0, 2, 16, False, True, True, True, False);
  AssertEquals('the check box first', 10, s.CheckX);
  AssertEquals('then the state image', 26, s.StateX);
  AssertEquals('its width and the gap to the image', 18, s.StateW);
  AssertEquals('then the image', 44, s.ImageX);
  AssertEquals('then the caption', 60, s.CaptionX);
  { with no image after it, the gap is the caption's }
  s := TyTreeCaptionSlots(10, 210, 96, 16, 0, 0, 6, 16, False, False, False, True, False);
  AssertEquals('alone: at the indent', 10, s.StateX);
  AssertEquals('its own width only', 16, s.StateW);
  AssertEquals('the caption after the caption gap', 10 + 16 + 4, s.CaptionX);
  { scaled }
  s := TyTreeCaptionSlots(0, 400, 192, 16, 0, 0, 2, 16, False, False, True, True, False);
  AssertEquals('at 192 PPI', 36, s.StateW);
  { none: as the overload without it }
  s := TyTreeCaptionSlots(10, 210, 96, 16, 0, 0, 2, 0, False, True, True, True, False);
  AssertEquals('no state image, no slot', 0, s.StateW);
  AssertEquals('the image right after the check box', 26, s.ImageX);
end;

{ Breaks when a mirrored walk leaves the state slot unreflected (it would sit on the caption
  side of the image). }
procedure TTreeStateImageTest.TestMirroredTheWalkReflectsIt;
var
  s: TTyTreeCaptionSlots;
begin
  s := TyTreeCaptionSlots(10, 210, 96, 16, 0, 0, 2, 16, False, True, True, True, True);
  AssertEquals('the check box against the right edge', 210 - 16, s.CheckX);
  AssertEquals('the state slot to its left', 210 - 16 - 18, s.StateX);
  AssertEquals('the image to the state slot''s left', 210 - 16 - 18 - 16, s.ImageX);
end;

{ Breaks when a node with no state index (or an index past the list) gets a slot -- its
  caption would move right of every other row's. }
procedure TTreeStateImageTest.TestANodeWithoutOneHasNoSlot;
var
  plain, withList: Integer;
begin
  FTree.Images := FRed;
  FTree.Items.AddChild(nil, 'Alpha');
  FTree.Items.AddChild(nil, 'Beta').StateIndex := 7;   { past the list }
  plain := FirstX(hpLabel, N(0));
  FTree.StateImages := FStates;
  withList := FirstX(hpLabel, N(0));
  AssertEquals('no state index: the caption has not moved', plain, withList);
  AssertEquals('no state slot', -1, FirstX(hpStateIcon, N(0)));
  AssertEquals('an index the list has not: no slot either', -1, FirstX(hpStateIcon, N(1)));
  AssertEquals('and the caption where the first row''s is', withList, FirstX(hpLabel, N(1)));
end;

{ Breaks when the state image is not drawn, drawn from the wrong list, or not left of the
  node's own image. }
procedure TTreeStateImageTest.TestItIsDrawnInItsSlotLeftOfTheImage;
var
  bmp: TBGRABitmap;
  y, sx, ix: Integer;
begin
  FTree.Images := FRed;
  FTree.StateImages := FStates;
  FTree.Options := FTree.Options + [toCheckSupport];
  with FTree.Items.AddChild(nil, 'Alpha') do
  begin
    ImageIndex := 0;
    StateIndex := 1;    { green }
    CheckType := ctCheckBox;
  end;
  FTree.Items.AddChild(nil, 'Beta').StateIndex := 0;   { blue, no image index, no check box }
  sx := FirstX(hpStateIcon, N(0));
  ix := FirstX(hpImage, N(0));
  AssertTrue('precondition: both slots', (sx >= 0) and (ix > sx));
  AssertTrue('the check box left of the state image', FirstX(hpCheckBox, N(0)) < sx);
  y := MidY(N(0));
  bmp := FTree.XRender;
  try
    AssertTrue('the green state image in its slot',
      CountColour(bmp, Rect(sx, y - 6, sx + ICON, y + 6), 0, 160, 0) > 100);
    AssertEquals('none of it in the image slot', 0,
      CountColour(bmp, Rect(ix, y - 6, ix + ICON, y + 6), 0, 160, 0));
    AssertTrue('the red image in its own slot',
      CountColour(bmp, Rect(ix, y - 6, ix + ICON, y + 6), 255, 0, 0) > 100);
    sx := FirstX(hpStateIcon, N(1));
    y := MidY(N(1));
    AssertTrue('the second row: the blue one',
      CountColour(bmp, Rect(sx, y - 6, sx + ICON, y + 6), 0, 0, 255) > 100);
  finally
    bmp.Free;
  end;
end;

{ Breaks when the hit test does not answer hpStateIcon over the state image, or answers it
  wider than the image and its gap; and when GetHitTestInfoAt does not say htOnStateIcon. }
procedure TTreeStateImageTest.TestTheHitTestFindsItWhereItIsDrawn;
var
  sx, lx, y: Integer;
  ht: THitTests;
begin
  FTree.Images := FRed;
  FTree.StateImages := FStates;
  with FTree.Items.AddChild(nil, 'Alpha') do
  begin
    ImageIndex := 0;
    StateIndex := 0;
  end;
  sx := FirstX(hpStateIcon, N(0));
  lx := LastX(hpStateIcon, N(0));
  AssertEquals('from the indent', 0, sx);
  AssertEquals('the icon and the gap to the image', ICON + 2 - 1, lx);
  AssertEquals('the image right after it', lx + 1, FirstX(hpImage, N(0)));
  y := MidY(N(0));
  ht := FTree.GetHitTestInfoAt(sx + 4, y);
  AssertTrue('htOnStateIcon', htOnStateIcon in ht);
  AssertTrue('on the item', htOnItem in ht);
  AssertFalse('not on the icon', htOnIcon in ht);
end;

{ Breaks when a click on the state image does not reach OnStateIconClick, reaches it for
  another node, or moves the selection as a click on the caption does. }
procedure TTreeStateImageTest.TestAClickFiresOnStateIconClickAndKeepsTheSelection;
var
  sx: Integer;
begin
  FTree.StateImages := FStates;
  FTree.Items.AddChild(nil, 'Alpha').StateIndex := 0;
  FTree.Items.AddChild(nil, 'Beta').StateIndex := 0;
  FTree.OnStateIconClick := @StateClicked;
  FTree.FocusedNode := N(0);
  sx := FirstX(hpStateIcon, N(1));
  FTree.XMouseDown(mbLeft, [], sx + 2, MidY(N(1)));
  FTree.XMouseUp(mbLeft, [], sx + 2, MidY(N(1)));
  AssertEquals('one click', 1, FClicks);
  AssertTrue('for the node clicked', FClicked = N(1));
  AssertTrue('the selection stays', FTree.Selected = N(0));
  { the caption still selects }
  FTree.XMouseDown(mbLeft, [], FirstX(hpLabel, N(1)) + 4, MidY(N(1)));
  AssertTrue('a click on the caption selects', FTree.Selected = N(1));
  AssertEquals('and is not the state image''s', 1, FClicks);
end;

{ Breaks when, with no handler, a click on the state image does nothing -- it is a click on
  the node then. }
procedure TTreeStateImageTest.TestUnhandledAClickSelectsTheNode;
begin
  FTree.StateImages := FStates;
  FTree.Items.AddChild(nil, 'Alpha').StateIndex := 0;
  FTree.Items.AddChild(nil, 'Beta').StateIndex := 0;
  FTree.FocusedNode := N(0);
  FTree.XMouseDown(mbLeft, [], FirstX(hpStateIcon, N(1)) + 2, MidY(N(1)));
  AssertTrue('the node clicked is selected', FTree.Selected = N(1));
end;

{ Breaks when a double click on a handled state image also expands the node. }
procedure TTreeStateImageTest.TestADoubleClickThereDoesNotExpand;
var
  sx: Integer;
begin
  FTree.StateImages := FStates;
  FTree.Items.AddChild(nil, 'Alpha').StateIndex := 0;
  FTree.Items.AddChild(FTree.Items[0], 'Child');
  FTree.OnStateIconClick := @StateClicked;
  sx := FirstX(hpStateIcon, N(0));
  AssertTrue('precondition: the slot', sx >= 0);
  FTree.XMouseDown(mbLeft, [], sx + 2, MidY(N(0)));
  FTree.XDblClick;
  AssertFalse('not expanded', FTree.Expanded[N(0)]);
  { off the state image the double click expands as always }
  FTree.XMouseDown(mbLeft, [], FirstX(hpLabel, N(0)) + 4, MidY(N(0)));
  FTree.XDblClick;
  AssertTrue('on the caption: expanded', FTree.Expanded[N(0)]);
end;

{ Breaks when the virtual mode's StateIndex[] is not kept on the node, or OnGetImageIndex is
  not asked for ikState (node 1 shows only what the event answers). }
procedure TTreeStateImageTest.TestTheVirtualModeKeepsItOnTheNodeAndTheEventDecides;
var
  n0, n1, n2: PTyTreeNode;
  bmp: TBGRABitmap;
  sx: Integer;
begin
  FTree.OnGetText := @VirtualText;
  FTree.StateImages := FStates;
  FTree.RootNodeCount := 3;
  n0 := FTree.RootNode^.FirstChild;
  n1 := n0^.NextSibling;
  n2 := n1^.NextSibling;
  AssertEquals('a new node has none', -1, FTree.StateIndex[n0]);
  FTree.StateIndex[n0] := 0;
  AssertEquals('kept on the node', 0, FTree.StateIndex[n0]);
  AssertTrue('n0: a slot from StateIndex[]', FirstX(hpStateIcon, n0) >= 0);
  AssertEquals('n1: no slot without the event', -1, FirstX(hpStateIcon, n1));
  FTree.OnGetImageIndex := @StateFromEvent;
  FAskState := 0;
  sx := FirstX(hpStateIcon, n1);
  AssertTrue('n1: a slot from the event', sx >= 0);
  AssertTrue('the event was asked for ikState', FAskState > 0);
  AssertTrue('n0 keeps its own', FirstX(hpStateIcon, n0) >= 0);
  AssertEquals('n2: none', -1, FirstX(hpStateIcon, n2));
  bmp := FTree.XRender;
  try
    AssertTrue('n1 drawn with the green one the event chose',
      CountColour(bmp, Rect(sx, MidY(n1) - 6, sx + ICON, MidY(n1) + 6), 0, 160, 0) > 100);
  finally
    bmp.Free;
  end;
end;

{ Breaks when an item's StateIndex does not become its durable StateName against a list of
  ours, or the name does not follow a reorder of the list. }
procedure TTreeStateImageTest.TestTheItemKeepsItByName;
var
  coll: TTyImageCollection;
  lst: TTyVirtualImageList;
  bmp: TBGRABitmap;
  it: TTyTreeNodeItem;
begin
  coll := TTyImageCollection.Create(nil);
  lst := TTyVirtualImageList.Create(nil);
  try
    bmp := TBGRABitmap.Create(16, 16, BGRA(0, 0, 255));
    try coll.AddBitmap('blue', bmp); finally bmp.Free; end;
    bmp := TBGRABitmap.Create(16, 16, BGRA(0, 160, 0));
    try coll.AddBitmap('green', bmp); finally bmp.Free; end;
    lst.Collection := coll;
    lst.Names.Text := 'blue' + LineEnding + 'green';
    FTree.StateImages := lst;
    it := FTree.Items.AddChild(nil, 'Alpha');
    it.StateIndex := 1;
    AssertEquals('the index became the name', 'green', it.StateName);
    lst.Names.Text := 'green' + LineEnding + 'blue';
    AssertEquals('the name follows the reorder', 0, it.StateIndex);
    AssertEquals('and the tree reads it', 0, FTree.StateIndex[it.Node]);
    FTree.StateIndex[it.Node] := 1;
    AssertEquals('writing through the tree writes the item', 'blue', it.StateName);
  finally
    FTree.StateImages := nil;
    lst.Free;
    coll.Free;
  end;
end;

{ Breaks when an icon-font glyph state image is drawn in its own black instead of the row's
  ink, here the selection's white on a full-row selection. }
procedure TTreeStateImageTest.TestAGlyphTakesTheRowsInk;
var
  coll: TTyImageCollection;
  fnt: TTyIconFont;
  lst: TTyVirtualImageList;
  bmp: TBGRABitmap;
  sx, y: Integer;
begin
  coll := TTyImageCollection.Create(nil);
  fnt := TTyIconFont.Create(nil);
  lst := TTyVirtualImageList.Create(nil);
  try
    fnt.FontFamily := 'Arial';
    fnt.MapGlyph('block', $2588);
    lst.Collection := coll;
    lst.IconFont := fnt;
    lst.Names.Text := 'block';
    FCtl.LoadThemeCss(THEME_CSS + ' TyTreeNode { color: #1EAA5A; }');
    FTree.StateImages := lst;
    FTree.Items.AddChild(nil, 'Alpha').StateIndex := 0;
    sx := FirstX(hpStateIcon, N(0));
    y := MidY(N(0));
    bmp := FTree.XRender;
    try
      AssertTrue('the glyph in the row''s ink',
        CountColour(bmp, Rect(sx, y - 8, sx + ICON, y + 8), $1E, $AA, $5A) > 20);
    finally
      bmp.Free;
    end;
    FTree.Options := FTree.Options + [toFullRowSelect];
    FTree.HideSelection := False;
    FTree.FocusedNode := N(0);
    bmp := FTree.XRender;
    try
      AssertTrue('selected: the selection''s ink',
        CountColour(bmp, Rect(sx, y - 8, sx + ICON, y + 8), 255, 255, 255) > 20);
    finally
      bmp.Free;
    end;
  finally
    FTree.StateImages := nil;
    lst.Free;
    fnt.Free;
    coll.Free;
  end;
end;

{ Breaks when the measured row width (the horizontal scroll range) leaves the state slot out. }
procedure TTreeStateImageTest.TestTheScrollWidthCountsIt;
var
  r0: Integer;
begin
  FTree.Items.AddChild(nil, 'A rather long caption to measure');
  FTree.StateImages := FStates;
  FTree.XRender.Free;
  r0 := FTree.RangeX;
  AssertTrue('precondition: measured', r0 > 0);
  FTree.Items[0].StateIndex := 0;
  FTree.XRender.Free;
  AssertEquals('wider by the state image and the caption gap', r0 + ICON + 0, FTree.RangeX);
end;

{ Breaks when an item cannot name its tree (LCL's TTreeNode.TreeView) -- the Object
  Inspector's StateIndex / StateName pickers read the state images through it. }
procedure TTreeStateImageTest.TestAnItemKnowsItsTree;
var
  c: TTyTreeNodes;
begin
  FTree.Items.AddChild(nil, 'Alpha');
  AssertTrue('its tree', FTree.Items[0].TreeView = TTyCustomTreeView(FTree));
  c := TTyTreeNodes.Create(nil);
  try
    AssertTrue('an item of no tree: nil', c.AddChild(nil, 'x').TreeView = nil);
  finally
    c.Free;
  end;
end;

{ Breaks when the item's StateIndex / StateName have no picture picker in the Object
  Inspector, or the one ImageIndex / ImageName have (which shows Images, not StateImages).
  The editors need IDEIntf, which tests/ cannot link: what the design source registers is read,
  as test.designeditors does. }
procedure TTreeStateImageTest.TestStateIndexAndStateNameHavePicturePickers;
var
  regs: TStringList;
  i: Integer;
  ty, base, prop, ed, idxEd, nameEd: string;

  function Sq(const S: string): string;
  var k: Integer;
  begin
    Result := '';
    for k := 1 to Length(S) do
      if S[k] > ' ' then Result := Result + S[k];
  end;

begin
  idxEd := '';
  nameEd := '';
  regs := TStringList.Create;
  try
    CollectPropertyEditorRegistrations(regs);
    for i := 0 to regs.Count - 1 do
      if SplitEditorRegistration(regs[i], ty, base, prop, ed) and (Sq(base) = 'TTyTreeNodeItem') then
      begin
        if SameText(Sq(prop), '''StateIndex''') or SameText(Sq(prop), 'StateIndex') then idxEd := Sq(ed);
        if SameText(Sq(prop), '''StateName''') or SameText(Sq(prop), 'StateName') then nameEd := Sq(ed);
      end;
  finally
    regs.Free;
  end;
  AssertEquals('StateIndex: the state image index picker', 'TTyTreeStateIndexPropertyEditor', idxEd);
  AssertEquals('StateName: the state image name picker', 'TTyTreeStateNamePropertyEditor', nameEd);
end;

{ ── #706 icons wider than the indent ──────────────────────────────────────── }

function TTreeWideIconTest.SizedList(AW, AH: Integer): TImageList;
var
  b: TBitmap;
begin
  Result := TImageList.Create(nil);
  Result.Width := AW;
  Result.Height := AH;
  b := TBitmap.Create;
  try
    b.PixelFormat := pf24bit;
    b.SetSize(AW, AH);
    b.Canvas.Brush.Color := RGBToColor(255, 0, 0);
    b.Canvas.FillRect(0, 0, AW, AH);
    Result.Add(b, nil);
  finally
    b.Free;
  end;
end;

procedure TTreeWideIconTest.SetUp;
begin
  inherited SetUp;
  FTree.DefaultNodeHeight := 28;   { a 24 px icon does not hang over the row }
end;

procedure TTreeWideIconTest.TearDown;
begin
  if FTree <> nil then FTree.Images := nil;
  FreeAndNil(FList);
  inherited TearDown;
end;

procedure TTreeWideIconTest.UseIcons(AW, AH: Integer);
var
  old: TImageList;
begin
  old := FList;
  FList := SizedList(AW, AH);
  FTree.Images := FList;
  old.Free;
end;

{ the first and the last column of AR in which a pixel is ink: dark (AInk), or the icon's red }
procedure TTreeWideIconTest.Span(ABmp: TBGRABitmap; const AR: TRect; AInk: Boolean;
  out AFirst, ALast: Integer);
var
  x, y: Integer;
  p: TBGRAPixel;
  hit: Boolean;
begin
  AFirst := -1;
  ALast := -1;
  for x := Max(0, AR.Left) to Min(ABmp.Width, AR.Right) - 1 do
    for y := Max(0, AR.Top) to Min(ABmp.Height, AR.Bottom) - 1 do
    begin
      p := ABmp.GetPixel(x, y);
      if AInk then hit := (p.red < 110) and (p.green < 110) and (p.blue < 110)
      else hit := (p.red > 215) and (p.green < 40) and (p.blue < 40);
      if not hit then Continue;
      if AFirst < 0 then AFirst := x;
      ALast := x;
      Break;
    end;
end;

procedure TTreeWideIconTest.CheckCaptionClearOfIcon(const AWhat: string; AIconW: Integer);
var
  bmp: TBGRABitmap;
  r: TRect;
  left0, ink0, red0, red1, ink1, img, x: Integer;
  lst: TCustomImageList;
  part: TTyTreeHitPart;
begin
  { where the caption's first dark pixel is from its left edge, read off a tree with no icon }
  lst := FTree.Images;
  FTree.Images := nil;
  AssertTrue(AWhat + ': precondition: the row is on screen', FTree.DisplayTextLeft(N(0), left0));
  AssertTrue(FTree.GetCellRect(N(0), -1, r));
  bmp := FTree.XRender;
  try
    Span(bmp, r, True, ink0, x);
  finally
    bmp.Free;
  end;
  AssertTrue(AWhat + ': precondition: the caption is drawn', ink0 >= left0);
  Dec(ink0, left0);

  FTree.Images := lst;
  img := FirstX(hpImage, N(0));
  AssertEquals(AWhat + ': the icon''s place is as wide as the icon', img + AIconW - 1,
    LastX(hpImage, N(0)));
  AssertTrue(AWhat + ': the label follows it',
    (FTree.GetNodeAtPoint(img + AIconW, MidY(N(0)), part) = N(0)) and (part = hpLabel));
  bmp := FTree.XRender;
  try
    Span(bmp, r, False, red0, red1);
    AssertEquals(AWhat + ': the icon is drawn from its place''s edge', img, red0);
    AssertEquals(AWhat + ': all of it', img + AIconW - 1, red1);
    AssertTrue(FTree.DisplayTextLeft(N(0), left0));
    AssertEquals(AWhat + ': the caption starts at the gap after the icon', img + AIconW + 2, left0);
    Span(bmp, r, True, ink1, x);
    AssertEquals(AWhat + ': and nothing of it is under the icon', left0 + ink0, ink1);
  finally
    bmp.Free;
  end;
end;

{ Breaks when the image slot is Indent wide whatever the icon is: the icon, drawn after the
  text, covers the first 8 px of the caption, and the hit test calls them the label. }
procedure TTreeWideIconTest.TestTheCaptionStartsRightOfTheIcon;
begin
  FTree.Items.AddChild(nil, 'HHHH').ImageIndex := 0;
  UseIcons(24, 24);
  CheckCaptionClearOfIcon('Indent 16', 24);
  { the indent moves the levels, not the icon's place }
  FTree.Indent := 4;
  CheckCaptionClearOfIcon('Indent 4', 24);
end;

{ The same through the multi-column paint, in a main column that is not the first one. }
procedure TTreeWideIconTest.TestInAColumnTreeToo;
begin
  FTree.Items.AddChild(nil, 'HHHH').ImageIndex := 0;
  FTree.Header.Columns.Add.Width := 60;
  FTree.Header.Columns.Add.Width := 200;
  FTree.Header.MainColumn := 1;
  UseIcons(24, 24);
  CheckCaptionClearOfIcon('main column 1', 24);
end;

{ Breaks when an icon no wider than the indent moves anything: the slot is the indent's then,
  as it always was. The walk without an icon width is what every tree laid out with. }
procedure TTreeWideIconTest.TestAnIconThatFitsLeavesEverythingWhereItWas;
var
  ppi, ind, w, lvl: Integer;
  chk, rtl: Boolean;
  was, now: TTyTreeCaptionSlots;
  s: string;
  x: Integer;
begin
  for ppi in [96, 120, 144, 192] do
    for ind in [16, 20] do
      for w := 0 to MulDiv(ind, ppi, 96) do
        for lvl := 0 to 2 do
          for chk := False to True do
            for rtl := False to True do
            begin
              was := TyTreeCaptionSlots(10, 410, ppi, ind, lvl, 4, 2, 16, True, chk, True, True, rtl);
              now := TyTreeCaptionSlots(10, 410, ppi, ind, lvl, 4, 2, 16, w, True, chk, True, True, rtl);
              s := Format('ppi %d indent %d icon %d level %d', [ppi, ind, w, lvl]);
              AssertEquals(s + ': ImageX', was.ImageX, now.ImageX);
              AssertEquals(s + ': ImageW', was.ImageW, now.ImageW);
              AssertEquals(s + ': StateX', was.StateX, now.StateX);
              AssertEquals(s + ': CheckX', was.CheckX, now.CheckX);
              AssertEquals(s + ': CaptionX', was.CaptionX, now.CaptionX);
              AssertEquals(s + ': CaptionRight', was.CaptionRight, now.CaptionRight);
            end;
  { and the tree itself: a small icon, and one exactly as wide as the indent }
  FTree.Items.AddChild(nil, 'HHHH').ImageIndex := 0;
  for w in [8, 16] do
  begin
    UseIcons(w, w);
    AssertEquals('the icon at the indent', 0, FirstX(hpImage, N(0)));
    AssertEquals('its place as wide as the indent', 15, LastX(hpImage, N(0)));
    AssertTrue(FTree.DisplayTextLeft(N(0), x));
    AssertEquals('the caption where it was', 16 + 2, x);
  end;
  FTree.Indent := 32;
  UseIcons(24, 24);
  AssertEquals('an icon that fits a wider indent', 31, LastX(hpImage, N(0)));
end;

{ 150%, right to left, with a check box and a state image: every slot in its place from the
  right edge, the icon at 1.5 times its size, the caption left of it. Breaks when the slot is
  taken in logical pixels, or widened after the walk was reflected. }
procedure TTreeWideIconTest.TestMirroredWithAStateImageAndACheckBoxAt150;
var
  coll: TTyImageCollection;
  lst: TTyVirtualImageList;
  bmp: TBGRABitmap;
  r, tr: TRect;
  a, b: Integer;
begin
  coll := TTyImageCollection.Create(nil);
  lst := TTyVirtualImageList.Create(nil);
  try
    bmp := TBGRABitmap.Create(48, 48, BGRA(255, 0, 0));
    try coll.AddBitmap('red', bmp); finally bmp.Free; end;
    lst.Collection := coll;
    lst.DefaultSize := 24;
    lst.Names.Text := 'red';
    FTree.Font.PixelsPerInch := 144;
    FTree.BiDiMode := bdRightToLeft;
    FTree.Options := FTree.Options + [toCheckSupport];
    FTree.StateImages := FStates;
    FTree.Images := lst;
    with FTree.Items.AddChild(nil, 'HHHH') do
    begin
      ImageIndex := 0;
      StateIndex := 0;
      CheckType := ctCheckBox;
    end;
    AssertEquals('the check box at the right edge', 300 - 24, FirstX(hpCheckBox, N(0)));
    AssertEquals('the state image and its gap left of it', 276 - 27, FirstX(hpStateIcon, N(0)));
    AssertEquals('the icon left of that, 36 px wide', 249 - 36, FirstX(hpImage, N(0)));
    AssertEquals('up to the state image', 248, LastX(hpImage, N(0)));
    AssertTrue(FTree.DisplayRect(N(0), True, tr));
    AssertEquals('the caption ends at the gap before the icon', 213 - 3, tr.Right);
    AssertTrue(FTree.DisplayRect(N(0), False, r));
    bmp := FTree.XRenderAt(144);
    try
      Span(bmp, r, False, a, b);
      AssertEquals('the icon is drawn there', 213, a);
      AssertEquals('all of it', 248, b);
      Span(bmp, Rect(r.Left, r.Top, 249, r.Bottom), True, a, b);
      AssertTrue('the caption is drawn', a >= 0);
      AssertTrue('left of the icon', b < 213);
    finally
      bmp.Free;
    end;
  finally
    FTree.Images := nil;
    FTree.StateImages := nil;
    lst.Free;
    coll.Free;
  end;
end;

{ Breaks when the in-place editor, or the line that marks a drop, keeps a place of its own for
  the caption. }
procedure TTreeWideIconTest.TestTheEditorAndTheDropMarkFollowTheCaption;
var
  bmp: TBGRABitmap;
  r: TRect;
  x, first: Integer;
begin
  FTree.Items.AddChild(nil, 'Alpha').ImageIndex := 0;
  FTree.Items.AddChild(nil, 'Beta').ImageIndex := 0;
  UseIcons(24, 24);
  FTree.Options := FTree.Options + [toEditable, toNodeDrag];
  AssertTrue('the editor opens', FTree.EditNode(N(0), -1));
  AssertEquals('over the caption', 24 + 2, FTree.Editor.Left);
  FTree.CancelEdit;
  FTree.XDragState(N(0), N(1), dmAbove);
  AssertTrue(FTree.GetCellRect(N(1), -1, r));
  bmp := FTree.XRender;
  try
    first := -1;
    for x := 0 to 299 do
      if (bmp.GetPixel(x, r.Top).blue > 200) and (bmp.GetPixel(x, r.Top).red < 100) then
      begin
        first := x;
        Break;
      end;
    AssertEquals('the drop line starts at the caption', 24 + 2, first);
  finally
    bmp.Free;
    FTree.EndNodeDrag;
  end;
end;

{ Breaks when the horizontal range is measured with an icon as wide as the indent. }
procedure TTreeWideIconTest.TestTheScrollWidthCountsTheIcon;
var
  r0: Integer;
begin
  FTree.Items.AddChild(nil, 'A rather long caption to measure').ImageIndex := 0;
  UseIcons(16, 16);
  FTree.XRender.Free;
  r0 := FTree.RangeX;
  AssertTrue('precondition: measured', r0 > 0);
  UseIcons(24, 24);
  FTree.XRender.Free;
  AssertEquals('wider by what the icon is wider', r0 + 8, FTree.RangeX);
end;

{ A list of LCL's need not be square: such an icon is centred in a square as high as it is, so a
  wide one began left of its place, over the check box, and a tall one ended right of it.
  Breaks when a place that is wide enough is not where the icon is drawn, in either paint. }
procedure TTreeWideIconTest.TestAnIconThatIsNotSquareStaysInItsPlace;
var
  what: string;

  procedure Check(AW, AH, AFirst, ALast: Integer);
  var
    bmp: TBGRABitmap;
    r: TRect;
    a, b: Integer;
  begin
    UseIcons(AW, AH);
    AssertTrue(FTree.GetCellRect(N(0), -1, r));
    bmp := FTree.XRender;
    try
      Span(bmp, r, False, a, b);
      AssertEquals(Format('%s %d x %d: the first column of the icon', [what, AW, AH]), AFirst, a);
      AssertEquals(Format('%s %d x %d: the last', [what, AW, AH]), ALast, b);
    finally
      bmp.Free;
    end;
  end;

var
  columns: Boolean;
begin
  FTree.Options := FTree.Options + [toCheckSupport];
  with FTree.Items.AddChild(nil, 'HHHH') do
  begin
    ImageIndex := 0;
    CheckType := ctCheckBox;   { 16 px }
  end;
  for columns := False to True do
  begin
    if columns then
    begin
      FTree.Header.Columns.Add.Width := 300;
      what := 'columns';
    end
    else
      what := 'no columns';
    FTree.BiDiMode := bdLeftToRight;
    Check(24, 12, 16, 16 + 23);
    Check(16, 24, 16, 16 + 15);
    { it fits in the indent and never reached the caption: where it always was }
    Check(16, 12, 16 - 2, 16 + 13);
    { mirrored, the caption is on the other side: a wide one that fits reached it }
    FTree.BiDiMode := bdRightToLeft;
    Check(24, 12, 300 - 16 - 24, 300 - 16 - 1);
    Check(16, 12, 300 - 16 - 16, 300 - 16 - 1);
  end;
end;

procedure TTreeWideIconTest.DrawDefault(Sender: TTyCustomTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect);
begin
  Sender.DefaultDrawCell(ACanvas, Node, Column, ACellRect);
end;

procedure TTreeWideIconTest.FirstImage(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  Kind: TTyVTImageKind; Column: Integer; var Ghosted: Boolean; var ImageIndex: Integer);
begin
  ImageIndex := 0;
end;

{ Breaks when DefaultDrawCell, which an owner-draw handler calls, puts the icon elsewhere than
  the tree's own paint. }
procedure TTreeWideIconTest.TestDefaultDrawCellDrawsTheSame;
var
  bmp: TBGRABitmap;
  r: TRect;
  a, b, c, d, w: Integer;
begin
  FTree.Items.AddChild(nil, 'HHHH').ImageIndex := 0;
  AssertTrue(FTree.DisplayRect(N(0), False, r));
  for w in [12, 24] do
  begin
    UseIcons(24, w);
    FTree.Options := FTree.Options - [toOwnerDraw];
    FTree.OnDrawNode := nil;
    bmp := FTree.XRender;
    try
      Span(bmp, r, False, a, b);
    finally
      bmp.Free;
    end;
    FTree.Options := FTree.Options + [toOwnerDraw];
    FTree.OnDrawNode := @DrawDefault;
    bmp := FTree.XRender;
    try
      Span(bmp, r, False, c, d);
    finally
      bmp.Free;
    end;
    AssertEquals('the icon''s left edge', a, c);
    AssertEquals('and its right edge', b, d);
  end;
end;

{ Breaks when DefaultDrawCell gives a cell that is not the main one its image, its indent or the
  look of the selected caption, or the main one that of the rest of the row. }
procedure TTreeWideIconTest.TestDefaultDrawCellDrawsEveryColumnTheSame;
var
  a, b: TBGRABitmap;
  x, y, off: Integer;
  full: Boolean;
  p, q: TBGRAPixel;
  r0, r1: TRect;
  first: PTyTreeNode;
begin
  FTree.Header.Columns.Add.Width := 140;
  FTree.Header.Columns.Add.Width := 140;
  EveryCellSays('Alpha', 2);
  FTree.OnGetImageIndex := @FirstImage;
  UseIcons(24, 24);
  FTree.HideSelection := False;
  first := FTree.GetFirst;
  FTree.FocusedNode := first;
  AssertTrue(FTree.GetCellRect(first, 1, r0) and FTree.GetCellRect(first^.NextSibling, 1, r1));
  for full := False to True do
  begin
    FTree.OnDrawNode := nil;
    FTree.Options := [];
    if full then FTree.Options := [toFullRowSelect];
    a := FTree.XRender;
    FTree.OnDrawNode := @DrawDefault;
    FTree.Options := FTree.Options + [toOwnerDraw];
    b := FTree.XRender;
    try
      off := 0;
      for y := r0.Top to r1.Bottom - 1 do
        for x := r0.Left to r0.Right - 1 do
        begin
          p := a.GetPixel(x, y);
          q := b.GetPixel(x, y);
          if Abs(p.red - q.red) + Abs(p.green - q.green) + Abs(p.blue - q.blue) > 60 then Inc(off);
        end;
      AssertEquals(BoolToStr(full, 'full row', 'caption only') + ': the second column', 0, off);
      Span(a, r1, True, x, y);
      AssertTrue('precondition: it has text', x >= 0);
      { the main column's text on the selection, in the selection's white }
      AssertTrue(FTree.DisplayTextLeft(first, x));
      AssertTrue(BoolToStr(full, 'full row', 'caption only') + ': the selected caption',
        CountColour(b, Rect(x, r0.Top, x + 25, r0.Bottom), 255, 255, 255) > 8);
    finally
      a.Free;
      b.Free;
    end;
  end;
end;

{ ── #416 OnBeforeCellPaint ────────────────────────────────────────────────── }

const
  YELLOW_R = 255; YELLOW_G = 220; YELLOW_B = 0;

procedure TTreeBeforeCellPaintTest.Backdrop(Sender: TTyCustomTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState;
  var DefaultDraw: Boolean);
begin
  Inc(FCalls);
  if (FProbeCol <> -2) and (Column <> FProbeCol) then Exit;
  ACanvas.Brush.Style := bsSolid;
  if Column = FKeepCol then
  begin
    ACanvas.Brush.Color := RGBToColor(255, 0, 255);   { magenta: the handler's own cell }
    DefaultDraw := False;
  end
  else
    ACanvas.Brush.Color := RGBToColor(YELLOW_R, YELLOW_G, YELLOW_B);
  ACanvas.FillRect(ACellRect);
end;

procedure TTreeBeforeCellPaintTest.Nothing(Sender: TTyCustomTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState;
  var DefaultDraw: Boolean);
begin
  Inc(FCalls);
  SetLength(FSeenState, Node^.Index + 1);
  FSeenState[Node^.Index] := AState;
end;

procedure TTreeBeforeCellPaintTest.Square(Sender: TTyCustomTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState;
  var DefaultDraw: Boolean);
begin
  if (Node <> FSeenNode) or (Column <> FProbeCol) then Exit;
  FSeenRect := ACellRect;
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := RGBToColor(0, 200, 0);
  { at the cell's far end, clear of its caption, which is drawn over a backdrop }
  ACanvas.FillRect(Rect(ACellRect.Right - 10, ACellRect.Top + 4, ACellRect.Right - 4,
    ACellRect.Top + 10));
end;

procedure TTreeBeforeCellPaintTest.DefaultThenDot(Sender: TTyCustomTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect);
begin
  Inc(FCalls);
  Sender.DefaultDrawCell(ACanvas, Node, Column, ACellRect);
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := RGBToColor(0, 0, 220);
  ACanvas.FillRect(Rect(ACellRect.Right - 8, ACellRect.Top + 2, ACellRect.Right - 2,
    ACellRect.Top + 8));
end;

procedure TTreeBeforeCellPaintTest.ColumnText(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  Column: Integer; TextType: TTyVSTTextType; var CellText: string);
begin
  case Column of
    0: CellText := 'Name' + IntToStr(Node^.Index);
    1: CellText := 'WWWWWW';
  else
    CellText := 'C2';
  end;
end;

{ three columns, 120 | 100 | 80, no header band, a virtual tree of three rows }
procedure TTreeBeforeCellPaintTest.MakeColumns;
var
  c: TTyColumn;
begin
  FTree.OnGetTextWithType := @ColumnText;
  c := FTree.Header.Columns.Add as TTyColumn;
  c.Width := 120;
  c := FTree.Header.Columns.Add as TTyColumn;
  c.Width := 100;
  c := FTree.Header.Columns.Add as TTyColumn;
  c.Width := 80;
  FTree.Header.MainColumn := 0;
  FTree.Header.Options := [];
  FTree.RootNodeCount := 3;
end;

{ Breaks when what the handler paints does not reach the layer (no backdrop on screen), or
  reaches it over the caption instead of under it (the text would be gone). }
procedure TTreeBeforeCellPaintTest.TestTheBackdropIsUnderTheText;
var
  bmp: TBGRABitmap;
  r: TRect;
begin
  FProbeCol := -2;
  FKeepCol := -99;
  FTree.Items.AddChild(nil, 'Alpha Beta');
  FTree.Items.AddChild(nil, 'Gamma');
  FTree.OnBeforeCellPaint := @Backdrop;
  AssertTrue(FTree.GetCellRect(N(0), -1, r));
  bmp := FTree.XRender;
  try
    AssertTrue('the handler was asked', FCalls >= 2);
    AssertTrue('the backdrop is on screen',
      CountColour(bmp, r, YELLOW_R, YELLOW_G, YELLOW_B) > (r.Right - r.Left) * 5);
    AssertTrue('the caption is drawn over it', CountColour(bmp, r, 0, 0, 0) > 20);
  finally
    bmp.Free;
  end;
end;

{ Breaks when the selection's ground of a full-row selection is not painted over the
  backdrop (the selected row would show the backdrop instead of being selected). }
procedure TTreeBeforeCellPaintTest.TestAFullRowSelectionIsOverTheBackdrop;
var
  bmp: TBGRABitmap;
  r0, r1: TRect;
begin
  FProbeCol := -2;
  FKeepCol := -99;
  FTree.Items.AddChild(nil, 'Alpha');
  FTree.Items.AddChild(nil, 'Beta');
  FTree.Options := FTree.Options + [toFullRowSelect];
  FTree.HideSelection := False;
  FTree.FocusedNode := N(1);
  FTree.OnBeforeCellPaint := @Backdrop;
  AssertTrue(FTree.GetCellRect(N(0), -1, r0));
  AssertTrue(FTree.GetCellRect(N(1), -1, r1));
  bmp := FTree.XRender;
  try
    AssertTrue('the plain row shows the backdrop',
      CountColour(bmp, r0, YELLOW_R, YELLOW_G, YELLOW_B) > 100);
    AssertEquals('the selected row does not', 0,
      CountColour(bmp, r1, YELLOW_R, YELLOW_G, YELLOW_B));
    AssertTrue('it shows the selection', CountColour(bmp, r1, $3B, $82, $F6) > 100);
  finally
    bmp.Free;
  end;
end;

{ Breaks when, without a full-row selection, the caption's highlight is not over the
  backdrop -- or when the rest of a selected row loses the backdrop. }
procedure TTreeBeforeCellPaintTest.TestTheCaptionHighlightIsOverTheBackdrop;
var
  bmp: TBGRABitmap;
  r, cap: TRect;
begin
  FProbeCol := -2;
  FKeepCol := -99;
  FTree.Items.AddChild(nil, 'Alpha');
  FTree.HideSelection := False;
  FTree.FocusedNode := N(0);
  FTree.OnBeforeCellPaint := @Backdrop;
  AssertTrue(FTree.GetCellRect(N(0), -1, r));
  AssertTrue(FTree.DisplayRect(N(0), True, cap));
  bmp := FTree.XRender;
  try
    AssertTrue('the caption is highlighted',
      CountColour(bmp, Rect(cap.Left, r.Top, cap.Left + 20, r.Bottom), $3B, $82, $F6) > 40);
    AssertTrue('the row beyond it keeps the backdrop',
      CountColour(bmp, Rect(r.Right - 60, r.Top, r.Right, r.Bottom), YELLOW_R, YELLOW_G, YELLOW_B) > 100);
  finally
    bmp.Free;
  end;
end;

{ Breaks when DefaultDraw := False does not leave the cell to the handler: the selection, or
  the cell's text, drawn over what it painted. The other cells are the tree's as usual. }
procedure TTreeBeforeCellPaintTest.TestDefaultDrawFalseLeavesTheCellToTheHandler;
var
  bmp: TBGRABitmap;
  c0, c1: TRect;
begin
  MakeColumns;
  FProbeCol := -2;
  FKeepCol := 1;
  FTree.Options := FTree.Options + [toFullRowSelect];
  FTree.HideSelection := False;
  FTree.FocusedNode := FTree.RootNode^.FirstChild;
  FTree.OnBeforeCellPaint := @Backdrop;
  AssertTrue(FTree.GetCellRect(FTree.RootNode^.FirstChild, 0, c0));
  AssertTrue(FTree.GetCellRect(FTree.RootNode^.FirstChild, 1, c1));
  bmp := FTree.XRender;
  try
    AssertEquals('the kept cell: all of it the handler''s magenta',
      (c1.Right - c1.Left) * (c1.Bottom - c1.Top), CountColour(bmp, c1, 255, 0, 255));
    AssertTrue('the main cell: selected', CountColour(bmp, c0, $3B, $82, $F6) > 100);
    AssertTrue('with its caption', CountColour(bmp, c0, 255, 255, 255) > 10);
  finally
    bmp.Free;
  end;
end;

{ Breaks when the canvas the handler gets is not addressed in GetCellRect's coordinates (the
  handler's square would land in the wrong place), or the rect it gets is not GetCellRect's. }
procedure TTreeBeforeCellPaintTest.TestTheCanvasIsAddressedByTheCellRect;
var
  bmp: TBGRABitmap;
  r: TRect;
  n2: PTyTreeNode;
begin
  MakeColumns;
  n2 := FTree.RootNode^.FirstChild^.NextSibling^.NextSibling;
  FSeenNode := n2;
  FProbeCol := 1;
  FTree.OnBeforeCellPaint := @Square;
  AssertTrue(FTree.GetCellRect(n2, 1, r));
  bmp := FTree.XRender;
  try
    AssertTrue('the rect handed over is GetCellRect''s', EqualRect(r, FSeenRect));
    AssertEquals('the square where the handler put it', 36,
      CountColour(bmp, Rect(r.Right - 10, r.Top + 4, r.Right - 4, r.Top + 10), 0, 200, 0));
    AssertEquals('and nowhere else', 36, CountColour(bmp, Rect(0, 0, bmp.Width, bmp.Height), 0, 200, 0));
  finally
    bmp.Free;
  end;
end;

{ Breaks when AState does not say the row is selected, or says it of a row that is not. }
procedure TTreeBeforeCellPaintTest.TestAStateSaysHowTheRowIsDrawn;
begin
  FTree.Items.AddChild(nil, 'Alpha');
  FTree.Items.AddChild(nil, 'Beta');
  FTree.HideSelection := False;
  FTree.FocusedNode := N(1);
  FTree.OnBeforeCellPaint := @Nothing;
  FTree.XRender.Free;
  AssertEquals('both rows asked', 2, Length(FSeenState));
  AssertFalse('row 0 is not selected', odSelected in FSeenState[0]);
  AssertTrue('row 1 is', odSelected in FSeenState[1]);
  FTree.HideSelection := True;   { unfocused: the selection is not shown }
  FTree.XRender.Free;
  AssertFalse('a hidden selection is not drawn selected', odSelected in FSeenState[1]);
end;

{ Breaks when the cell's pixels are copied back whether the handler changed them or not: a
  translucent ground (here none at all, the canvas shows through) would come back opaque. }
procedure TTreeBeforeCellPaintTest.TestAHandlerThatPaintsNothingChangesNothing;
var
  a, b: TBGRABitmap;
  x, y, diff: Integer;
begin
  FCtl.LoadThemeCss('TyTreeView { background: none; border-width: 0px; padding: 0px; } ' +
    'TyTreeNode { background: none; color: #000000; }');
  FTree.Items.AddChild(nil, 'Alpha');
  FTree.Items.AddChild(nil, 'Beta');
  a := FTree.XRender;
  FTree.OnBeforeCellPaint := @Nothing;
  b := FTree.XRender;
  try
    AssertTrue('the handler ran', FCalls > 0);
    diff := 0;
    for y := 0 to a.Height - 1 do
      for x := 0 to a.Width - 1 do
        if a.GetPixel(x, y) <> b.GetPixel(x, y) then Inc(diff);
    AssertEquals('the same picture', 0, diff);
  finally
    a.Free;
    b.Free;
  end;
end;

{ Breaks when DefaultDrawCell does not paint the cell's caption for a handler that replaces
  the cell (OnDrawNode) and wants the default under its own mark. }
procedure TTreeBeforeCellPaintTest.TestDefaultDrawCellPaintsTheCaptionForAnOwnerDrawHandler;
var
  bmp: TBGRABitmap;
  r: TRect;
begin
  FTree.Items.AddChild(nil, 'Alpha Beta');
  FTree.Options := FTree.Options + [toOwnerDraw];
  FTree.OnDrawNode := @DefaultThenDot;
  AssertTrue(FTree.GetCellRect(N(0), -1, r));
  bmp := FTree.XRender;
  try
    AssertTrue('the handler ran', FCalls > 0);
    AssertTrue('the default caption', CountColour(bmp, r, 0, 0, 0) > 20);
    AssertTrue('and the handler''s own mark', CountColour(bmp, r, 0, 0, 220) > 20);
  finally
    bmp.Free;
  end;
end;

procedure TTreeBeforeCellPaintTest.BlackFill(Sender: TTyCustomTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState;
  var DefaultDraw: Boolean);
begin
  Inc(FCalls);
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := clBlack;
  ACanvas.FillRect(ACellRect);
  DefaultDraw := False;
end;

procedure TTreeBeforeCellPaintTest.DefaultInside(Sender: TTyCustomTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState;
  var DefaultDraw: Boolean);
begin
  Inc(FCalls);
  Sender.DefaultDrawCell(ACanvas, Node, Column, ACellRect);
  DefaultDraw := False;
end;

procedure TTreeBeforeCellPaintTest.SmallMark(Sender: TTyCustomTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState;
  var DefaultDraw: Boolean);
begin
  Inc(FCalls);
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := RGBToColor(0, 0, 200);
  ACanvas.FillRect(Rect(ACellRect.Right - 10, ACellRect.Top + 4, ACellRect.Right - 4,
    ACellRect.Top + 10));
end;

{ Breaks when pixels the handler paints in the colour the cell had before it -- as the
  comparison saw it -- are taken for "not painted". The cell was read back as black once, and
  a black backdrop then never reached the screen. }
procedure TTreeBeforeCellPaintTest.TestABlackBackdropReachesTheScreen;
var
  bmp: TBGRABitmap;
  r: TRect;
begin
  FTree.Items.AddChild(nil, 'Alpha');
  FTree.OnBeforeCellPaint := @BlackFill;
  AssertTrue(FTree.GetCellRect(N(0), -1, r));
  bmp := FTree.XRender;
  try
    AssertTrue('the handler ran', FCalls > 0);
    AssertEquals('every pixel of the cell black', (r.Right - r.Left) * (r.Bottom - r.Top),
      CountColour(bmp, r, 0, 0, 0));
  finally
    bmp.Free;
  end;
end;

{ Breaks when black text the handler draws (here the default caption, through DefaultDrawCell)
  keeps only its anti-aliased edge: its black core is "unchanged" to a wrong snapshot. }
procedure TTreeBeforeCellPaintTest.TestBlackTextDrawnInTheHandlerKeepsItsCore;
var
  plain, hooked: TBGRABitmap;
  r: TRect;
  core0, core1: Integer;

  function Core(B: TBGRABitmap): Integer;
  var
    x, y: Integer;
    p: TBGRAPixel;
  begin
    Result := 0;
    for y := r.Top to r.Bottom - 1 do
      for x := r.Left to r.Right - 1 do
      begin
        p := B.GetPixel(x, y);
        if (p.red < 24) and (p.green < 24) and (p.blue < 24) then Inc(Result);
      end;
  end;

begin
  FTree.Items.AddChild(nil, 'Alpha Beta Gamma');
  AssertTrue(FTree.GetCellRect(N(0), -1, r));
  plain := FTree.XRender;
  FTree.OnBeforeCellPaint := @DefaultInside;
  hooked := FTree.XRender;
  try
    core0 := Core(plain);
    core1 := Core(hooked);
    AssertTrue('precondition: the caption has a black core', core0 > 20);
    AssertTrue(Format('the handler''s caption keeps it (%d of %d)', [core1, core0]),
      core1 * 10 >= core0 * 8);
  finally
    plain.Free;
    hooked.Free;
  end;
end;

{ Breaks when the pixels around what the handler painted come back from the bitmap opaque:
  a translucent ground (the canvas under it shows through) would turn solid around a mark. }
procedure TTreeBeforeCellPaintTest.TestATranslucentGroundStaysTranslucentAroundAMark;
var
  a, b: TBGRABitmap;
  r: TRect;
  x, y, diff: Integer;
begin
  FCtl.LoadThemeCss('TyTreeView { background: alpha(#FF0000, 0.3); border-width: 0px; ' +
    'padding: 0px; } TyTreeNode { background: none; color: #000000; }');
  FTree.Items.AddChild(nil, '');
  AssertTrue(FTree.GetCellRect(N(0), -1, r));
  FTree.OnBeforeCellPaint := @Nothing;
  a := FTree.XRender;
  FTree.OnBeforeCellPaint := @SmallMark;
  b := FTree.XRender;
  try
    AssertTrue('precondition: the ground is translucent (white shows through the red)',
      (a.GetPixel(r.Left + 5, r.Top + 5).green > 120));
    diff := 0;
    for y := r.Top to r.Bottom - 1 do
      for x := r.Left to r.Right - 1 do
        if not ((x >= r.Right - 10) and (x < r.Right - 4) and (y >= r.Top + 4) and
                (y < r.Top + 10)) then
          if a.GetPixel(x, y) <> b.GetPixel(x, y) then Inc(diff);
    AssertEquals('nothing changed outside the mark', 0, diff);
    AssertEquals('the mark itself is there', 36,
      CountColour(b, Rect(r.Right - 10, r.Top + 4, r.Right - 4, r.Top + 10), 0, 0, 200));
  finally
    a.Free;
    b.Free;
  end;
end;

{ ── #416 per-node hints ───────────────────────────────────────────────────── }

procedure TTreeNodeHintTest.HintPerCell(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  Column: Integer; var HintText: string);
begin
  Inc(FAsked);
  FSeed := HintText;
  if Sender.IsItemMode then
    HintText := HintText + '+'
  else
    HintText := Format('n%d c%d', [Node^.Index, Column]);
end;

procedure TTreeNodeHintTest.ColumnText(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  Column: Integer; TextType: TTyVSTTextType; var CellText: string);
begin
  CellText := 'x';
end;

{ CM_HINTSHOW as LCL sends it: the tree's own hint and its client rect going in }
procedure TTreeNodeHintTest.AskHint(X, Y: Integer; out AText: string; out ARect: TRect);
var
  info: THintInfo;
  msg: TLMessage;
begin
  info := Default(THintInfo);
  info.HintControl := FTree;
  info.CursorPos := Point(X, Y);
  info.HintStr := FTree.Hint;
  info.CursorRect := FTree.ClientRect;
  msg := Default(TLMessage);
  msg.Msg := CM_HINTSHOW;
  msg.LParam := PtrInt(@info);
  FTree.Dispatch(msg);
  AText := info.HintStr;
  ARect := info.CursorRect;
end;

{ Breaks when an item's Hint is not what the hint shows over its node, when a node without
  one does not fall back to the tree's Hint, or when the rect LCL asks again at is not the
  node's row (moving to the next node would keep the first one's hint). }
procedure TTreeNodeHintTest.TestAnItemsHintIsItsNodesHint;
var
  t: string;
  r, row: TRect;
begin
  FTree.Hint := 'the tree';
  FTree.Items.AddChild(nil, 'Alpha');
  FTree.Items.AddChild(nil, 'Beta').Hint := 'about Beta';
  AssertTrue(FTree.DisplayRect(N(1), False, row));
  AskHint(10, MidY(N(1)), t, r);
  AssertEquals('the item''s hint', 'about Beta', t);
  AssertTrue('asked again off its row', EqualRect(row, r));
  AskHint(10, MidY(N(0)), t, r);
  AssertEquals('none of its own: the tree''s', 'the tree', t);
  AssertTrue(FTree.DisplayRect(N(0), False, row));
  AssertTrue('its row too', EqualRect(row, r));
end;

{ Breaks when OnGetHint is not asked, is not told the column, or its rect is the row's in a
  tree whose handler answers per cell. }
procedure TTreeNodeHintTest.TestOnGetHintAnswersPerNodeAndColumn;
var
  c: TTyColumn;
  t: string;
  r, cell: TRect;
  n1: PTyTreeNode;
begin
  FTree.OnGetTextWithType := @ColumnText;
  c := FTree.Header.Columns.Add as TTyColumn;
  c.Width := 120;
  c := FTree.Header.Columns.Add as TTyColumn;
  c.Width := 100;
  FTree.Header.MainColumn := 0;
  FTree.Header.Options := [];
  FTree.RootNodeCount := 2;
  FTree.OnGetHint := @HintPerCell;
  n1 := FTree.RootNode^.FirstChild^.NextSibling;
  AskHint(150, MidY(n1), t, r);
  AssertEquals('node 1, column 1', 'n1 c1', t);
  AssertTrue(FTree.GetCellRect(n1, 1, cell));
  AssertTrue('asked again off the cell', EqualRect(cell, r));
  AskHint(20, MidY(n1), t, r);
  AssertEquals('node 1, column 0', 'n1 c0', t);
end;

{ Breaks when the handler does not get the item's own hint to start from. }
procedure TTreeNodeHintTest.TestTheEventIsSeededWithTheItemsHint;
var
  t: string;
  r: TRect;
begin
  FTree.Items.AddChild(nil, 'Alpha').Hint := 'own';
  FTree.OnGetHint := @HintPerCell;
  AskHint(10, MidY(N(0)), t, r);
  AssertEquals('seeded', 'own', FSeed);
  AssertEquals('and its answer shown', 'own+', t);
end;

{ Breaks when a tree with no node hints at all answers the message differently than it
  always did: its own hint would pop up again at every row. }
procedure TTreeNodeHintTest.TestWithoutNodeHintsTheHintIsAsBefore;
var
  t: string;
  r: TRect;
begin
  FTree.Hint := 'the tree';
  FTree.Items.AddChild(nil, 'Alpha');
  FTree.Items.AddChild(nil, 'Beta');
  AskHint(10, MidY(N(1)), t, r);
  AssertEquals('the tree''s hint', 'the tree', t);
  AssertTrue('over the whole tree', EqualRect(FTree.ClientRect, r));
end;

{ Breaks when, below the last node, the hint is not the tree's, or when its rect is not the
  whole empty strip under the rows: a rect at the pointer had LCL ask again at every move and
  the tree's hint walked with the pointer. }
procedure TTreeNodeHintTest.TestOffTheNodesTheTreesOwnHint;
var
  t: string;
  r, cr: TRect;
begin
  FTree.Hint := 'the tree';
  FTree.Items.AddChild(nil, 'Alpha').Hint := 'about Alpha';
  cr := FTree.ContentRect;
  AskHint(10, 150, t, r);
  AssertEquals('the tree''s own', 'the tree', t);
  AssertTrue(Format('the strip under the rows (%d,%d,%d,%d)', [r.Left, r.Top, r.Right, r.Bottom]),
    EqualRect(Rect(cr.Left, 20, cr.Right, cr.Bottom), r));
  AskHint(200, 60, t, r);
  AssertTrue('the same strip anywhere in it', EqualRect(Rect(cr.Left, 20, cr.Right, cr.Bottom), r));
end;

{ Breaks when the rows that have no hint of their own each name their own rect: the tree's
  hint then popped up again on every row. A run of them is one rect, and the last run takes in
  the strip below the rows. }
procedure TTreeNodeHintTest.TestRowsWithoutAHintShareOneRect;
var
  t: string;
  r, cr: TRect;
begin
  FTree.Hint := 'the tree';
  FTree.Items.AddChild(nil, 'A').Hint := 'about A';    { row 0:  0..20 }
  FTree.Items.AddChild(nil, 'B');                        { row 1: 20..40 }
  FTree.Items.AddChild(nil, 'C');                        { row 2: 40..60 }
  FTree.Items.AddChild(nil, 'D').Hint := 'about D';    { row 3: 60..80 }
  FTree.Items.AddChild(nil, 'E');                        { row 4: 80..100 }
  cr := FTree.ContentRect;
  AskHint(10, MidY(N(1)), t, r);
  AssertEquals('B: the tree''s', 'the tree', t);
  AssertTrue(Format('B and C share a rect (%d,%d,%d,%d)', [r.Left, r.Top, r.Right, r.Bottom]),
    EqualRect(Rect(cr.Left, 20, cr.Right, 60), r));
  AskHint(10, MidY(N(2)), t, r);
  AssertTrue('the same from C', EqualRect(Rect(cr.Left, 20, cr.Right, 60), r));
  AskHint(10, MidY(N(4)), t, r);
  AssertTrue('the last run takes in the strip below',
    EqualRect(Rect(cr.Left, 80, cr.Right, cr.Bottom), r));
  AskHint(10, 150, t, r);
  AssertTrue('and from the strip, the same rect', EqualRect(Rect(cr.Left, 80, cr.Right, cr.Bottom), r));
  AskHint(10, MidY(N(3)), t, r);
  AssertEquals('D: its own', 'about D', t);
  AssertTrue('its row', EqualRect(Rect(cr.Left, 60, cr.Right, 80), r));
end;

{ Breaks when the header band, which has no node, names a rect at the pointer: the tree's hint
  walked along the header. }
procedure TTreeNodeHintTest.TestTheHeaderBandIsOneRect;
var
  c: TTyColumn;
  t: string;
  r, cr: TRect;
begin
  FTree.Hint := 'the tree';
  c := FTree.Header.Columns.Add as TTyColumn;
  c.Width := 150;
  c := FTree.Header.Columns.Add as TTyColumn;
  c.Width := 100;
  FTree.Header.MainColumn := 0;
  FTree.Header.Options := [hoVisible];
  FTree.Items.AddChild(nil, 'A').Hint := 'about A';
  cr := FTree.ContentRect;
  AssertTrue('precondition: a header band', cr.Top > 0);
  AskHint(30, cr.Top div 2, t, r);
  AssertEquals('the tree''s', 'the tree', t);
  AssertTrue(Format('the band (%d,%d,%d,%d)', [r.Left, r.Top, r.Right, r.Bottom]),
    EqualRect(Rect(cr.Left, 0, cr.Right, cr.Top), r));
end;

{ #542: breaks when the tree's padding, outside ContentRect, names a rect of one pixel at the
  pointer (LCL then asks again at every move and the tree's own hint walks with it), or when
  the band above the rows leaves out the padding at its sides. }
procedure TTreeNodeHintTest.TestThePaddingIsOneRectPerSide;
var
  t: string;
  r, r2, cr: TRect;

  procedure Ask(X, Y: Integer; const AWhere: string);
  begin
    AskHint(X, Y, t, r);
    AssertEquals(AWhere + ': the tree''s own', 'the tree', t);
    AssertTrue(Format('%s: the rect (%d,%d,%d,%d) holds the pointer (%d,%d)',
      [AWhere, r.Left, r.Top, r.Right, r.Bottom, X, Y]), PtInRect(r, Point(X, Y)));
    AssertTrue(AWhere + ': more than a pixel', (r.Right - r.Left > 1) and (r.Bottom - r.Top > 1));
  end;

begin
  FTree.Hint := 'the tree';
  FTree.StyleOverride := '--treeview-margin: 0px; padding: 8px';
  FTree.Items.AddChild(nil, 'A').Hint := 'about A';
  FTree.Items.AddChild(nil, 'B');
  cr := FTree.ContentRect;
  AssertTrue('precondition: padding on every side', (cr.Left >= 8) and (cr.Top >= 8)
    and (cr.Right <= FTree.ClientWidth - 8) and (cr.Bottom <= FTree.ClientHeight - 8));
  { left padding, beside a row with a hint and one without }
  Ask(3, MidY(N(0)), 'left');
  r2 := r;
  Ask(5, MidY(N(1)) + 3, 'left again');
  AssertTrue('the left padding is one rect', EqualRect(r2, r));
  { right padding }
  Ask(FTree.ClientWidth - 3, MidY(N(0)), 'right');
  r2 := r;
  Ask(FTree.ClientWidth - 5, 120, 'right again');
  AssertTrue('the right padding is one rect', EqualRect(r2, r));
  { bottom padding }
  Ask(30, FTree.ClientHeight - 3, 'bottom');
  r2 := r;
  Ask(200, FTree.ClientHeight - 6, 'bottom again');
  AssertTrue('the bottom padding is one rect', EqualRect(r2, r));
  { top padding, at a corner: the band above the rows is the client's width }
  Ask(3, 3, 'top corner');
  r2 := r;
  Ask(150, 5, 'top middle');
  AssertTrue('the top padding is one rect', EqualRect(r2, r));
  { and over a row with a hint, inside the content, the row's hint as before }
  AskHint(cr.Left + 10, MidY(N(0)), t, r);
  AssertEquals('the row''s own', 'about A', t);
end;

{ Breaks when the item's Hint is lost in an Assign (the node editor's copy, a form copy). }
procedure TTreeNodeHintTest.TestTheItemsHintIsCopiedWithIt;
var
  other: TTyTreeView;
begin
  FTree.Items.AddChild(nil, 'Alpha').Hint := 'about Alpha';
  other := TTyTreeView.Create(nil);
  try
    other.Items.Assign(FTree.Items);
    AssertEquals('copied', 'about Alpha', other.Items[0].Hint);
  finally
    other.Free;
  end;
end;

{ ── #416 SaveToFile / LoadFromFile ────────────────────────────────────────── }

procedure TTreeSaveLoadTest.VirtualText(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  var Text: string);
begin
  Text := Format('L%d-%d', [Sender.GetNodeLevel(Node), Node^.Index]);
end;

procedure TTreeSaveLoadTest.VirtualInit(Sender: TTyCustomTreeView; ParentNode,
  Node: PTyTreeNode; var InitStates: TTyNodeInitStates);
begin
  if FVirtualKids and (Sender.GetNodeLevel(Node) = 0) then Include(InitStates, ivsHasChildren);
end;

procedure TTreeSaveLoadTest.VirtualKids(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  var ChildCount: Cardinal);
begin
  ChildCount := 2;
end;

function TTreeSaveLoadTest.Saved: RawByteString;
var
  ms: TMemoryStream;
begin
  ms := TMemoryStream.Create;
  try
    FTree.SaveToStream(ms);
    SetLength(Result, ms.Size);
    if ms.Size > 0 then Move(ms.Memory^, Result[1], ms.Size);
  finally
    ms.Free;
  end;
end;

procedure TTreeSaveLoadTest.Load(const ABytes: RawByteString);
var
  ms: TMemoryStream;
begin
  ms := TMemoryStream.Create;
  try
    if ABytes <> '' then ms.WriteBuffer(ABytes[1], Length(ABytes));
    ms.Position := 0;
    FTree.LoadFromStream(ms);
  finally
    ms.Free;
  end;
end;

procedure TTreeSaveLoadTest.CheckRoundTrip(const AName: string; const ABytes: RawByteString);
var
  back: RawByteString;
begin
  Load(ABytes);
  back := Saved;
  AssertEquals(AName + ': as many bytes', Length(ABytes), Length(back));
  AssertTrue(AName + ': the same bytes', CompareMem(@ABytes[1], @back[1], Length(ABytes)));
end;

{ Breaks when a level is not written as that many tabs before the caption, or a line does
  not end in the line break (LineEnding for a tree that never loaded a file). }
procedure TTreeSaveLoadTest.TestSaveWritesOneTabPerLevel;
var
  a: TTyTreeNodeItem;
begin
  a := FTree.Items.AddChild(nil, 'A');
  FTree.Items.AddChild(FTree.Items.AddChild(a, 'A1'), 'A1a');
  FTree.Items.AddChild(nil, 'B');
  AssertEquals('A' + LineEnding + #9'A1' + LineEnding + #9#9'A1a' + LineEnding + 'B' + LineEnding,
    string(Saved));
end;

{ Breaks when a loaded file's indentation does not become the tree's shape, or its captions
  keep the tabs. }
procedure TTreeSaveLoadTest.TestLoadBuildsTheTree;
var
  root: PTyTreeNode;
begin
  Load('Root'#13#10#9'Child'#13#10#9#9'Grand'#13#10#9'Second'#13#10'Other'#13#10);
  AssertEquals('five nodes', 5, FTree.Items.Count);
  AssertTrue('in the item mode', FTree.IsItemMode);
  AssertEquals('Grand', FTree.Items[2].Text);
  AssertEquals('its level', 2, FTree.Items[2].Level);
  root := FTree.RootNode^.FirstChild;
  AssertEquals('two top-level nodes', 2, Integer(FTree.RootNodeCount));
  AssertEquals('Root has two children', 2, Integer(root^.ChildCount));
  AssertEquals('the first of them', 'Child', FTree.NodeText[root^.FirstChild]);
  AssertEquals('which has Grand', 'Grand', FTree.NodeText[root^.FirstChild^.FirstChild]);
  AssertEquals('Other', FTree.NodeText[root^.NextSibling]);
end;

{ Breaks when a load and a save change the file: its line break (CR LF, LF, CR), whether its
  last line ends in one, a UTF-8 mark, an empty line, a caption with a break of another kind,
  or an empty file with only a mark in it. }
procedure TTreeSaveLoadTest.TestLoadThenSaveIsTheSameFile;
begin
  CheckRoundTrip('CR LF', 'A'#13#10#9'B'#13#10'C'#13#10);
  CheckRoundTrip('LF, no break at the end', 'A'#10#9'B'#10#9#9'C');
  CheckRoundTrip('CR', 'A'#13#9'B'#13);
  CheckRoundTrip('UTF-8 mark', #$EF#$BB#$BF'Wurzel'#13#10#9'Kind '#$C3#$A4#13#10);
  CheckRoundTrip('empty lines', 'A'#13#10#13#10#9#13#10'B'#13#10#13#10);
  CheckRoundTrip('another break inside a line', 'A'#10'B'#13#10'C'#10);
  CheckRoundTrip('only a mark', #$EF#$BB#$BF);
  CheckRoundTrip('one line, no break', 'Only');
end;

{ Breaks when a UTF-16 file (VCL's TEncoding.Unicode) is not read as its text, or is not
  written back in its own encoding and byte order. }
procedure TTreeSaveLoadTest.TestUTF16IsReadAsTextAndWrittenBack;
const
  { 'A' CR LF TAB 'ä' CR LF, little-endian }
  LE: RawByteString = #$FF#$FE'A'#0#13#0#10#0#9#0#$E4#0#13#0#10#0;
  BE: RawByteString = #$FE#$FF#0'A'#0#13#0#10#0#9#0#$E4#0#13#0#10;
begin
  Load(LE);
  AssertEquals('two nodes', 2, FTree.Items.Count);
  AssertEquals('the second, as UTF-8', #$C3#$A4, FTree.Items[1].Text);
  AssertEquals('one level down', 1, FTree.Items[1].Level);
  CheckRoundTrip('UTF-16 LE', LE);
  CheckRoundTrip('UTF-16 BE', BE);
end;

{ Breaks when leading spaces are taken as indentation (VCL counts them; no file a tree writes
  has them, and a caption that begins with spaces would not come back). }
procedure TTreeSaveLoadTest.TestLeadingSpacesAreCaption;
begin
  Load('A'#10'  B'#10);
  AssertEquals('two top-level nodes', 0, FTree.Items[1].Level);
  AssertEquals('the spaces kept', '  B', FTree.Items[1].Text);
  CheckRoundTrip('spaces', 'A'#10'  B'#10);
end;

{ Breaks when a line indented two levels deeper than the one before it, or a first line
  indented at all, is loaded as something -- or when the tree is touched before the file is
  found wrong. }
procedure TTreeSaveLoadTest.TestABadIndentRaisesAndLeavesTheTree;
var
  raised: Boolean;
begin
  FTree.Items.AddChild(nil, 'Kept');
  raised := False;
  try
    Load('A'#10#9#9'B'#10);
  except
    on E: ETreeViewError do
    begin
      raised := True;
      AssertTrue('the message names the line', Pos('2', E.Message) > 0);
    end;
  end;
  AssertTrue('two levels at once raises', raised);
  AssertEquals('the tree is as it was', 1, FTree.Items.Count);
  AssertEquals('Kept', FTree.Items[0].Text);
  raised := False;
  try
    Load(#9'A'#10);
  except
    on E: ETreeViewError do raised := True;
  end;
  AssertTrue('an indented first line raises', raised);
end;

{ Breaks when an empty file leaves nodes behind -- a virtual tree's too. }
procedure TTreeSaveLoadTest.TestAnEmptyFileEmptiesTheTree;
begin
  FTree.Items.AddChild(nil, 'A');
  Load('');
  AssertEquals('no items', 0, FTree.Items.Count);
  AssertEquals('no nodes', 0, Integer(FTree.RootNodeCount));
  FTree.RootNodeCount := 3;   { back in the virtual mode, no text events }
  Load('');
  AssertEquals('a virtual tree''s nodes too', 0, Integer(FTree.RootNodeCount));
end;

{ Breaks when a virtual tree is not saved from its nodes, with the captions OnGetText gives
  and the levels the nodes have; and when a node is saved before it is initialised. }
procedure TTreeSaveLoadTest.TestTheVirtualModeSavesItsNodes;
var
  n0: PTyTreeNode;
begin
  FVirtualKids := True;
  FTree.OnGetText := @VirtualText;
  FTree.OnInitNode := @VirtualInit;
  FTree.OnInitChildren := @VirtualKids;
  FTree.RootNodeCount := 2;
  n0 := FTree.RootNode^.FirstChild;
  FTree.InitNode(n0);
  FTree.Expanded[n0] := True;
  AssertEquals('L0-0' + LineEnding + #9'L1-0' + LineEnding + #9'L1-1' + LineEnding +
    'L0-1' + LineEnding, string(Saved));
end;

{ Breaks when a tree whose captions come from OnGetText loads a file anyway (the file's
  captions and the event's would both claim the nodes) or loses its nodes trying. }
procedure TTreeSaveLoadTest.TestATreeWithTextEventsDoesNotLoad;
var
  raised: Boolean;
begin
  FTree.OnGetText := @VirtualText;
  FTree.RootNodeCount := 2;
  raised := False;
  try
    Load('A'#10);
  except
    on E: ETyTreeItemMode do raised := True;
  end;
  AssertTrue('refused', raised);
  AssertEquals('the nodes stay', 2, Integer(FTree.RootNodeCount));
  AssertFalse('still virtual', FTree.IsItemMode);
end;

{ Breaks when SaveToFile / LoadFromFile do not go through the stream versions. }
procedure TTreeSaveLoadTest.TestTheFileVersionsAgree;
var
  fn: string;
  other: TTyTreeView;
begin
  FTree.Items.AddChild(FTree.Items.AddChild(nil, 'A'), 'B');
  fn := GetTempFileName(GetTempDir, 'tytree');
  other := TTyTreeView.Create(nil);
  try
    FTree.SaveToFile(fn);
    other.LoadFromFile(fn);
    AssertEquals('both nodes', 2, other.Items.Count);
    AssertEquals('B', other.Items[1].Text);
    AssertEquals(1, other.Items[1].Level);
  finally
    other.Free;
    DeleteFile(fn);
  end;
end;

{ ── #416 SortType ──────────────────────────────────────────────────────────── }

type
  PTvVclText = ^string;

procedure TTreeSortTypeTest.DataText(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  var Text: string);
begin
  Text := PTvVclText(Sender.GetNodeData(Node))^;
end;

procedure TTreeSortTypeTest.FreeData(Sender: TTyCustomTreeView; Node: PTyTreeNode);
begin
  Finalize(PTvVclText(Sender.GetNodeData(Node))^);
end;

procedure TTreeSortTypeTest.ByData(Sender: TTyCustomTreeView; Node1, Node2: PTyTreeNode;
  Column: Integer; var CompareResult: Integer);
begin
  CompareResult := PtrInt(Sender.NodeItem[Node1].Data) - PtrInt(Sender.NodeItem[Node2].Data);
end;

{ column 1 orders by the caption's length, anything else alphabetically }
procedure TTreeSortTypeTest.ByLengthInColumn1(Sender: TTyCustomTreeView; Node1,
  Node2: PTyTreeNode; Column: Integer; var CompareResult: Integer);
begin
  if Column = 1 then
    CompareResult := Length(Sender.NodeText[Node1]) - Length(Sender.NodeText[Node2])
  else
    CompareResult := CompareText(Sender.NodeText[Node1], Sender.NodeText[Node2]);
end;

function TTreeSortTypeTest.Order(AParent: PTyTreeNode): string;
var
  c: PTyTreeNode;
begin
  Result := '';
  if AParent = nil then AParent := FTree.RootNode;
  c := AParent^.FirstChild;
  while c <> nil do
  begin
    if Result <> '' then Result := Result + ',';
    Result := Result + FTree.NodeText[c];
    c := c^.NextSibling;
  end;
end;

function TTreeSortTypeTest.ItemOrder: string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to FTree.Items.Count - 1 do
  begin
    if Result <> '' then Result := Result + ',';
    Result := Result + FTree.Items[i].Text;
  end;
end;

function TTreeSortTypeTest.AddVirtual(AParent: PTyTreeNode; const AText: string): PTyTreeNode;
begin
  Result := FTree.AddChild(AParent);
  PTvVclText(FTree.GetNodeData(Result))^ := AText;   { the data comes after AddChild }
end;

procedure TTreeSortTypeTest.MakeItems;
var
  c: TTyTreeNodeItem;
begin
  FTree.Items.AddChild(nil, 'Beta');
  FTree.Items.AddChild(nil, 'Alpha');
  c := FTree.Items.AddChild(nil, 'Gamma');
  FTree.Items.AddChild(c, 'zulu');
  FTree.Items.AddChild(c, 'yankee');
end;

{ Breaks when setting SortType leaves the tree as it was, or sorts only the levels on screen
  (Gamma's children are collapsed). }
procedure TTreeSortTypeTest.TestSettingItSortsEveryLevel;
begin
  MakeItems;
  FTree.SortType := stText;
  AssertEquals('the top level', 'Alpha,Beta,Gamma', Order(nil));
  AssertEquals('a collapsed level too', 'yankee,zulu', Order(FTree.Items[2].Node));
  AssertEquals('the items follow', 'Alpha,Beta,Gamma,yankee,zulu', ItemOrder);
end;

{ Breaks when an item added later is not in its place as Items.Add* returns -- the nodes and
  the items both. }
procedure TTreeSortTypeTest.TestAnItemAddedLaterTakesItsPlace;
begin
  MakeItems;
  FTree.SortType := stText;
  FTree.Items.AddChild(nil, 'Delta');
  AssertEquals('the nodes', 'Alpha,Beta,Delta,Gamma', Order(nil));
  AssertEquals('the items', 'Alpha,Beta,Delta,Gamma,yankee,zulu', ItemOrder);
  FTree.Items.AddChild(FTree.Items[3], 'xray');
  AssertEquals('a child too', 'xray,yankee,zulu', Order(FTree.Items[3].Node));
  FTree.Items.Add(FTree.Items[0], 'Aardvark');
  AssertEquals('Add (a sibling)', 'Aardvark,Alpha,Beta,Delta,Gamma', Order(nil));
end;

{ Breaks when an item whose Text changes keeps its old place (LCL's TTreeNode.SetText). }
procedure TTreeSortTypeTest.TestARenamedItemMoves;
begin
  MakeItems;
  FTree.SortType := stText;
  FTree.Items[0].Text := 'Omega';   { was Alpha }
  AssertEquals('Beta,Gamma,Omega', Order(nil));
end;

{ Breaks when stNone sorts anything: a tree without SortType keeps the order it was given. }
procedure TTreeSortTypeTest.TestStNoneKeepsTheOrderGiven;
begin
  MakeItems;
  FTree.Items.AddChild(nil, 'Aardvark');
  AssertEquals('as added', 'Beta,Alpha,Gamma,Aardvark', Order(nil));
  FTree.SortType := stText;
  FTree.SortType := stNone;
  FTree.Items.AddChild(nil, 'Abacus');
  AssertEquals('stNone again: appended', 'Aardvark,Alpha,Beta,Gamma,Abacus', Order(nil));
end;

{ Breaks when stData sorts without OnCompareNodes (LCL does not), or does not re-sort a node
  whose Data changes. }
procedure TTreeSortTypeTest.TestStDataSortsByTheHandlerAndOnData;
begin
  FTree.Items.AddChild(nil, 'one').Data := Pointer(30);
  FTree.Items.AddChild(nil, 'two').Data := Pointer(10);
  FTree.SortType := stData;
  AssertEquals('no handler: no order', 'one,two', Order(nil));
  FTree.OnCompareNodes := @ByData;
  FTree.SortType := stNone;
  FTree.SortType := stData;
  AssertEquals('by Data', 'two,one', Order(nil));
  FTree.Items.AddChild(nil, 'three').Data := Pointer(20);
  AssertEquals('a new one by its Data', 'two,three,one', Order(nil));
  FTree.Items[0].Data := Pointer(99);   { two }
  AssertEquals('a changed Data moves it', 'three,one,two', Order(nil));
end;

{ Breaks when a virtual tree's nodes, whose captions come from data filled in after AddChild,
  are not in order once the tree is looked at -- hit-tested, painted, or at EndUpdate. }
procedure TTreeSortTypeTest.TestTheVirtualModeSortsBeforeItIsLookedAt;
var
  first: PTyTreeNode;
  top: Integer;
begin
  FTree.NodeDataSize := SizeOf(string);
  FTree.OnGetText := @DataText;
  FTree.OnFreeNode := @FreeData;
  FTree.SortType := stText;
  AddVirtual(nil, 'Kilo');
  AddVirtual(nil, 'Echo');
  first := FTree.GetNodeAtOffset(0, top);
  AssertEquals('a hit test sees the order', 'Echo', FTree.NodeText[first]);
  AddVirtual(nil, 'Bravo');
  FTree.XRender.Free;
  AssertEquals('so does a paint', 'Bravo,Echo,Kilo', Order(nil));
  FTree.BeginUpdate;
  AddVirtual(nil, 'Alpha');
  AddVirtual(nil, 'Foxtrot');
  FTree.EndUpdate;
  AssertEquals('and EndUpdate', 'Alpha,Bravo,Echo,Foxtrot,Kilo', Order(nil));
  AddVirtual(nil, 'Charlie');
  FTree.FlushPendingSorts;
  AssertEquals('and FlushPendingSorts', 'Alpha,Bravo,Charlie,Echo,Foxtrot,Kilo', Order(nil));
end;

{ Breaks when a node added to a tree the header has sorted goes where SortType's own order
  would put it instead of where the header's does. }
procedure TTreeSortTypeTest.TestTheHeadersOrderStands;
var
  c: TTyColumn;
begin
  c := FTree.Header.Columns.Add as TTyColumn;
  c.Width := 150;
  c := FTree.Header.Columns.Add as TTyColumn;
  c.Width := 100;
  FTree.Header.MainColumn := 0;
  FTree.Header.Options := [hoVisible, hoHeaderClickAutoSort];
  FTree.OnCompareNodes := @ByLengthInColumn1;
  FTree.Items.AddChild(nil, 'zz');
  FTree.Items.AddChild(nil, 'a');
  FTree.Items.AddChild(nil, 'yyy');
  FTree.SortType := stText;
  AssertEquals('SortType''s order (the handler, column -1)', 'a,yyy,zz', Order(nil));
  FTree.Header.SortColumn := 1;     { the header sorts by column 1: by length }
  AssertEquals('the header''s order', 'a,zz,yyy', Order(nil));
  FTree.Items.AddChild(nil, 'bbbb');
  AssertEquals('a new node in the header''s order', 'a,zz,yyy,bbbb', Order(nil));
end;

procedure TTreeSortTypeTest.CountingByText(Sender: TTyCustomTreeView; Node1, Node2: PTyTreeNode;
  Column: Integer; var CompareResult: Integer);
begin
  Inc(FCompares);
  CompareResult := CompareText(Sender.NodeText[Node1], Sender.NodeText[Node2]);
  if CompareResult = 0 then
    CompareResult := PtrInt(Sender.NodeItem[Node1].Data) - PtrInt(Sender.NodeItem[Node2].Data);
end;

{ Breaks when SortType sorts a level again for a change of an item that is not its sort key
  (an icon, a state image, a check mark, a hint): LCL and VCL sort again for the Text under
  stText / stBoth and the Data under stData / stBoth, and nothing else -- a loop over a
  thousand items' StateIndex took seconds. Counts the compares, so it does not depend on the
  machine's speed. }
procedure TTreeSortTypeTest.TestOnlyAChangedSortKeySortsAgain;
var
  i: Integer;
  it: TTyTreeNodeItem;
begin
  FTree.Images := FRed;
  FTree.StateImages := FStates;
  FTree.Options := FTree.Options + [toCheckSupport];
  FTree.Items.BeginUpdate;
  try
    for i := 0 to 39 do
      FTree.Items.AddChild(nil, Format('item %.2d', [(i * 17) mod 40]));
  finally
    FTree.Items.EndUpdate;
  end;
  FTree.OnCompareNodes := @CountingByText;
  FTree.SortType := stText;
  FCompares := 0;
  for i := 0 to FTree.Items.Count - 1 do
  begin
    it := FTree.Items[i];
    it.StateIndex := 1;
    it.ImageIndex := 0;
    it.SelectedIndex := 0;
    it.CheckType := ctCheckBox;
    it.CheckState := csChecked;
    it.Expanded := True;
    it.Hint := 'h';
  end;
  AssertEquals('no sort for a change that is not the key', 0, FCompares);
  FTree.Items[0].Text := 'zzz';
  AssertTrue('a new Text sorts again', FCompares > 0);
  AssertEquals('and the item went to its place', 'zzz', FTree.Items[FTree.Items.Count - 1].Text);
  FCompares := 0;
  FTree.Items[FTree.Items.Count - 1].StateIndex := 0;
  AssertEquals('the new Text is heard once, not again at its next change', 0, FCompares);
  FTree.Items[0].Data := Pointer(5);
  AssertEquals('under stText a new Data is not the key', 0, FCompares);
  FTree.SortType := stData;
  FCompares := 0;
  FTree.Items[1].Text := 'aaa';
  AssertEquals('under stData a new Text is not the key', 0, FCompares);
  FTree.Items[1].Data := Pointer(7);
  AssertTrue('but a new Data is', FCompares > 0);
end;

{ Breaks when a node dropped (MoveNode) among siblings SortType keeps in order stays where it
  was dropped. }
procedure TTreeSortTypeTest.TestADroppedNodeGoesToItsPlace;
begin
  MakeItems;
  FTree.SortType := stText;
  AssertTrue('the move', FTree.MoveNode(FTree.Items[0].Node, FTree.Items[2].Node, dmBelow));
  FTree.FlushPendingSorts;
  AssertEquals('back in its place', 'Alpha,Beta,Gamma', Order(nil));
  AssertTrue('a drop into another level',
    FTree.MoveNode(ItemNode('Beta'), ItemNode('Gamma'), dmOn));
  FTree.FlushPendingSorts;
  AssertEquals('sorted among its new siblings', 'Beta,yankee,zulu', Order(ItemNode('Gamma')));
end;

{ ── #416 MultiSelectStyle ──────────────────────────────────────────────────── }

procedure TTreeMultiSelectBase.SelChanged(Sender: TObject);
begin
  Inc(FChanges);
end;

{ A (A1, A2), B, C -- a multi-select item tree; AExpand opens A }
procedure TTreeMultiSelectBase.MakeTree(AExpand: Boolean);
var
  a: TTyTreeNodeItem;
begin
  a := FTree.Items.AddChild(nil, 'A');
  FTree.Items.AddChild(a, 'A1');
  FTree.Items.AddChild(a, 'A2');
  FTree.Items.AddChild(nil, 'B');
  FTree.Items.AddChild(nil, 'C');
  FTree.Options := FTree.Options + [toMultiSelect];
  if AExpand then FTree.Expanded[a.Node] := True;
  FTree.OnSelectionChanged := @SelChanged;
end;

function TTreeMultiSelectBase.Item(const AText: string): PTyTreeNode;
var
  i: Integer;
begin
  for i := 0 to FTree.Items.Count - 1 do
    if FTree.Items[i].Text = AText then Exit(FTree.Items[i].Node);
  Result := nil;
end;

procedure TTreeMultiSelectBase.Click(const AText: string; AShift: TShiftState);
var
  nd: PTyTreeNode;
  x, y: Integer;
begin
  nd := Item(AText);
  x := FirstX(hpLabel, nd) + 3;
  y := MidY(nd);
  FTree.XMouseDown(mbLeft, AShift, x, y);
  FTree.XMouseUp(mbLeft, AShift, x, y);
end;

{ the selected captions, in tree order, comma-joined -- the hidden ones too }
function TTreeMultiSelectBase.Selection: string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to FTree.Items.Count - 1 do
    if FTree.NodeSelected[FTree.Items[i].Node] then
    begin
      if Result <> '' then Result := Result + ',';
      Result := Result + FTree.Items[i].Text;
    end;
end;

{ Breaks when the default changes what a multi-select tree has always done: Ctrl toggles,
  Shift ranges over what is on screen. }
procedure TTreeMultiSelectStyleTest.TestTheDefaultIsCtrlShiftAndOnScreen;
begin
  MakeTree(False);
  AssertTrue('the default', FTree.MultiSelectStyle = TyTreeDefaultMultiSelectStyle);
  Click('A', []);
  Click('C', [ssShift]);
  AssertEquals('a range on screen', 'A,B,C', Selection);
  Click('B', [ssCtrl]);
  AssertEquals('Ctrl takes one out', 'A,C', Selection);
end;

{ Breaks when a Ctrl+click (or Ctrl+Space) adds to the selection without msControlSelect. }
procedure TTreeMultiSelectStyleTest.TestWithoutControlSelectCtrlIsAPlainClick;
begin
  MakeTree(False);
  FTree.MultiSelectStyle := [msShiftSelect, msVisibleOnly];
  Click('B', []);
  Click('C', [ssCtrl]);
  AssertEquals('only the node clicked', 'C', Selection);
  FTree.XKeyDown(VK_SPACE, [ssCtrl]);   { the focus is on C }
  AssertEquals('Ctrl+Space does not take it out either', 'C', Selection);
end;

{ Breaks when Shift (or Ctrl+Shift, or Shift with a key) selects a range without
  msShiftSelect. }
procedure TTreeMultiSelectStyleTest.TestWithoutShiftSelectShiftIsAPlainClick;
begin
  MakeTree(False);
  FTree.MultiSelectStyle := [msControlSelect, msVisibleOnly];
  Click('A', []);
  Click('C', [ssShift]);
  AssertEquals('Shift+click: only the node clicked', 'C', Selection);
  Click('A', [ssShift, ssCtrl]);
  AssertEquals('Ctrl+Shift+click: only the node clicked', 'A', Selection);
  FTree.XKeyDown(VK_DOWN, [ssShift]);
  AssertEquals('Shift+Down: a plain move', 'B', Selection);
  FTree.XKeyDown(VK_END, [ssShift]);
  AssertEquals('Shift+End: a plain move too', 'C', Selection);
end;

{ Breaks when a Shift range leaves out a collapsed branch's nodes without msVisibleOnly, or
  takes them in with it. }
procedure TTreeMultiSelectStyleTest.TestVisibleOnlyDecidesWhetherARangeGoesIntoBranches;
begin
  MakeTree(False);
  Click('A', []);
  Click('C', [ssShift]);
  AssertEquals('msVisibleOnly: on screen', 'A,B,C', Selection);
  FTree.MultiSelectStyle := [msControlSelect, msShiftSelect];
  Click('A', []);
  Click('C', [ssShift]);
  AssertEquals('without: the collapsed branch too', 'A,A1,A2,B,C', Selection);
  FTree.XKeyDown(VK_UP, [ssShift]);
  AssertEquals('a range from the keys too', 'A,A1,A2,B', Selection);
end;

{ Breaks when msSiblingOnly lets a range keep nodes that are not the target's siblings. }
procedure TTreeMultiSelectStyleTest.TestSiblingOnlyKeepsARangeToTheTargetsSiblings;
begin
  MakeTree(True);
  FTree.MultiSelectStyle := TyTreeDefaultMultiSelectStyle + [msSiblingOnly];
  Click('A', []);
  Click('C', [ssShift]);
  AssertEquals('A1 and A2 let go', 'A,B,C', Selection);
end;

{ Breaks when msSiblingOnly lets a Ctrl+click add a node of another level alongside the
  selection instead of the selection giving way to it. }
procedure TTreeMultiSelectStyleTest.TestSiblingOnlyCtrlClickLetsTheOthersGo;
begin
  MakeTree(True);
  FTree.MultiSelectStyle := TyTreeDefaultMultiSelectStyle + [msSiblingOnly];
  Click('A1', []);
  Click('A2', [ssCtrl]);
  AssertEquals('siblings: both', 'A1,A2', Selection);
  Click('B', [ssCtrl]);
  AssertEquals('another level: it alone', 'B', Selection);
  Click('C', [ssCtrl]);
  AssertEquals('and its siblings', 'B,C', Selection);
  Click('A1', []);
  Click('C', [ssCtrl, ssShift]);
  AssertEquals('an added range: the target''s siblings', 'B,C', Selection);
  FTree.SelectAll;
  AssertEquals('SelectAll: the focused node''s siblings', 'A,B,C', Selection);
end;

{ Breaks when turning msSiblingOnly on leaves a selection across levels as it was, or
  changes it without OnSelectionChanged. }
procedure TTreeMultiSelectStyleTest.TestTurningSiblingOnlyOnTrimsTheSelection;
begin
  MakeTree(True);
  Click('A1', []);
  Click('B', [ssCtrl]);
  AssertEquals('precondition', 'A1,B', Selection);
  FChanges := 0;
  FTree.MultiSelectStyle := FTree.MultiSelectStyle + [msSiblingOnly];
  AssertEquals('the focused node''s level stays', 'B', Selection);
  AssertEquals('and the change is told', 1, FChanges);
  AssertEquals('the count follows', 1, FTree.SelectionCount);
end;

{ Breaks when a range without msVisibleOnly selects the children of a node hidden with
  NodeVisible[] (a filtered-out branch is not in the tree for the user). }
procedure TTreeMultiSelectStyleTest.TestARangeIntoBranchesLeavesHiddenNodesOut;
var
  y: TTyTreeNodeItem;
begin
  FTree.Items.AddChild(nil, 'X');
  y := FTree.Items.AddChild(nil, 'Y');
  FTree.Items.AddChild(y, 'Y1');
  FTree.Items.AddChild(y, 'Y2');
  FTree.Items.AddChild(nil, 'Z');
  FTree.Options := FTree.Options + [toMultiSelect];
  FTree.MultiSelectStyle := [msControlSelect, msShiftSelect];
  FTree.NodeVisible[ItemNode('Y')] := False;
  Click('X', []);
  Click('Z', [ssShift]);
  AssertEquals('the hidden branch is not taken in', 'X,Z', Selection);
end;

{ ── #705 the multi-selection from code ────────────────────────────────────── }

procedure TTreeSelectFromCodeTest.LogChange(Sender: TTyCustomTreeView; Node: PTyTreeNode);
begin
  FLog := FLog + 'change ' + Sender.NodeText[Node] + ';';
end;

procedure TTreeSelectFromCodeTest.LogFocus(Sender: TTyCustomTreeView; Node: PTyTreeNode);
begin
  FLog := FLog + 'focus ' + Sender.NodeText[Node] + ';';
end;

procedure TTreeSelectFromCodeTest.LogChanging(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  var Allowed: Boolean);
begin
  FLog := FLog + 'changing ' + Sender.NodeText[Node] + ';';
end;

procedure TTreeSelectFromCodeTest.RefuseChange(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  var Allowed: Boolean);
begin
  Inc(FRefused);
  Allowed := False;
end;

procedure TTreeSelectFromCodeTest.LogSel(Sender: TObject);
begin
  FLog := FLog + 'selection ' + IntToStr(FTree.SelectedCount) + ';';
end;

procedure TTreeSelectFromCodeTest.VirtualText(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  var Text: string);
begin
  Text := 'N' + IntToStr(Node^.Index);
end;

procedure TTreeSelectFromCodeTest.MakeLogged(AExpand, AMulti: Boolean);
begin
  MakeTree(AExpand);
  if not AMulti then FTree.Options := FTree.Options - [toMultiSelect];
  FTree.OnSelectionChanged := @LogSel;
  FTree.OnChange := @LogChange;
  FTree.OnFocusChanged := @LogFocus;
  FTree.OnChanging := @LogChanging;
  Forget;
end;

procedure TTreeSelectFromCodeTest.Forget;
begin
  FLog := '';
  FTree.Invalidations := 0;
end;

procedure TTreeSelectFromCodeTest.CheckLog(const AWhat, AExpected: string);
begin
  AssertEquals(AWhat + ': the events', AExpected, FLog);
  AssertEquals(AWhat + ': repainted', AExpected <> '', FTree.Invalidations > 0);
end;

{ Breaks when AddToSelection lets the others go, does not report or repaint, reports more than
  a Ctrl+click does or in another order, or leaves the focus or the range's start elsewhere. }
procedure TTreeSelectFromCodeTest.TestAddToSelectionIsACtrlClick;
var
  clicked: string;
begin
  MakeLogged(False, True);
  Click('A', []);
  Forget;
  Click('C', [ssCtrl]);
  AssertEquals('precondition: the click', 'A,C', Selection);
  clicked := FLog;
  AssertEquals('precondition: one report', 'changing C;focus C;selection 2;', clicked);

  Click('A', []);
  Forget;
  FTree.AddToSelection(Item('C'));
  AssertEquals('added, the other kept', 'A,C', Selection);
  AssertEquals('counted', 2, FTree.SelectedCount);
  CheckLog('as the click', clicked);
  AssertTrue('the focus on it', FTree.FocusedNode = Item('C'));
  AssertTrue('the current node too', FTree.Selected = Item('C'));
  Click('B', [ssShift]);
  AssertEquals('a range starts at it', 'B,C', Selection);

  { the focused node, taken out of the selection: the focus has nowhere to move to }
  Click('B', [ssCtrl]);
  AssertEquals('precondition: taken out', 'C', Selection);
  Forget;
  FTree.AddToSelection(Item('B'));
  AssertEquals('put back', 'B,C', Selection);
  CheckLog('put back', 'selection 2;');
end;

{ Breaks when a node selected before stays, one under a collapsed parent included, when the
  report comes once a node, or when the last node given is not the focused one and the start
  of a range. }
procedure TTreeSelectFromCodeTest.TestSelectNodesMakesExactlyTheseTheSelection;
begin
  MakeLogged(True, True);
  Click('A1', []);
  Click('B', [ssCtrl]);
  FTree.Expanded[Item('A')] := False;
  AssertEquals('precondition: one is out of sight', 'A1,B', Selection);
  Forget;
  FTree.SelectNodes([Item('C'), Item('A')]);
  AssertEquals('these and no others', 'A,C', Selection);
  AssertEquals('counted', 2, FTree.SelectedCount);
  CheckLog('one report', 'changing A;focus A;selection 2;');
  AssertTrue('the focus on the last one given', FTree.FocusedNode = Item('A'));
  Click('B', [ssShift]);
  AssertEquals('a range starts at it', 'A,B', Selection);
end;

{ The last node given has the focus afterwards and starts the next range, also when what is
  selected stays the same. Breaks when it does not, when a selection that did not change is
  reported as changed, or when anything is when the focus is there too; the order and a node
  given twice make no other set. And when a set of which all are selected, but with others
  beside them, is taken for the same one. }
procedure TTreeSelectFromCodeTest.TestTheSameSelectionMovesTheFocusOnly;
begin
  MakeLogged(False, True);
  FTree.SelectNodes([Item('A'), Item('C')]);
  AssertEquals('precondition', 'A,C', Selection);
  Forget;
  FTree.AddToSelection(Item('C'));
  CheckLog('one that is selected and has the focus', '');
  FTree.SelectNodes([Item('A'), Item('C'), Item('C')]);
  CheckLog('the same set and the same last one', '');
  AssertEquals('still selected', 'A,C', Selection);
  AssertEquals('and counted once each', 2, FTree.SelectedCount);

  FTree.AddToSelection(Item('A'));
  AssertEquals('no other selection', 'A,C', Selection);
  CheckLog('one that is selected takes the focus', 'changing A;focus A;');
  Click('B', [ssShift]);
  AssertEquals('and starts the range', 'A,B', Selection);

  FTree.SelectNodes([Item('A'), Item('C')]);
  Forget;
  FTree.SelectNodes([Item('C'), Item('A')]);
  AssertEquals('no other selection', 'A,C', Selection);
  CheckLog('the same set in another order', 'changing A;focus A;');
  Click('B', [ssShift]);
  AssertEquals('the range from its last one', 'A,B', Selection);

  FTree.SelectNodes([Item('A'), Item('C')]);
  Forget;
  FTree.SelectNodes([Item('A')]);
  AssertEquals('fewer is another set', 'A', Selection);
  CheckLog('fewer', 'changing A;focus A;selection 1;');
end;

{ OnChanging is asked about the focus, as by a Ctrl+click: refused, the focus stays and the
  selection changes. In a single-select tree the two are one move, and neither happens. }
procedure TTreeSelectFromCodeTest.TestAVetoKeepsTheFocus;
var
  clicked: string;
begin
  MakeLogged(False, True);
  Click('A', []);
  FTree.OnChanging := @RefuseChange;
  Click('C', [ssCtrl]);
  clicked := Selection;
  AssertEquals('precondition: the click', 'A,C', clicked);
  Click('C', [ssCtrl]);
  Forget;
  FTree.AddToSelection(Item('C'));
  AssertEquals('selected, as by the click', clicked, Selection);
  CheckLog('the selection alone', 'selection 2;');
  AssertTrue('the focus stays', FTree.FocusedNode = Item('A'));
  FTree.Options := FTree.Options - [toMultiSelect];
  Forget;
  FTree.AddToSelection(Item('B'));
  CheckLog('one selected node: nothing', '');
  AssertEquals('A', Selection);
end;

{ Breaks when nil, the root or a node hidden with NodeVisible[], or one under it, is selected
  or counts as the last one given. }
procedure TTreeSelectFromCodeTest.TestWhatTheMouseCannotReachIsSkipped;
begin
  MakeLogged(True, True);
  FTree.NodeVisible[Item('A')] := False;
  FTree.SelectNodes([Item('B')]);
  Forget;
  FTree.AddToSelection(nil);
  FTree.AddToSelection(FTree.RootNode);
  FTree.AddToSelection(Item('A'));
  FTree.AddToSelection(Item('A1'));
  CheckLog('none of them can be selected', '');
  AssertEquals('B', Selection);
  FTree.SelectNodes([Item('C'), nil, FTree.RootNode, Item('A'), Item('A1')]);
  AssertEquals('the one that can', 'C', Selection);
  AssertEquals(1, FTree.SelectedCount);
  AssertTrue('and it is the last', FTree.FocusedNode = Item('C'));
end;

{ A collapsed branch is not hidden: the node is selected in it, and shows when it opens. }
procedure TTreeSelectFromCodeTest.TestANodeOfACollapsedBranch;
begin
  MakeLogged(False, True);
  FTree.SelectNodes([Item('B'), Item('A2')]);
  AssertEquals('A2,B', Selection);
  AssertFalse('nothing was expanded for it', FTree.Expanded[Item('A')]);
end;

{ Breaks when a single-select tree ends up with more than one node, or reports each of them. }
procedure TTreeSelectFromCodeTest.TestWithoutMultiSelectOneNodeAtMost;
begin
  MakeLogged(False, False);
  FTree.SelectNodes([Item('A'), Item('B'), Item('C')]);
  AssertEquals('the last one given', 'C', Selection);
  AssertEquals(1, FTree.SelectedCount);
  CheckLog('one change', 'changing C;change C;focus C;');
  Forget;
  FTree.AddToSelection(Item('A'));
  AssertEquals('it takes the place of the other', 'A', Selection);
  AssertEquals(1, FTree.SelectedCount);
  CheckLog('one change', 'changing A;change A;focus A;');
  Forget;
  FTree.AddToSelection(Item('A'));
  FTree.SelectNodes([Item('B'), Item('A')]);
  CheckLog('the same node', '');
  FTree.NodeSelected[Item('B')] := True;   { the focus stays on A }
  Forget;
  FTree.SelectNodes([Item('B')]);
  CheckLog('one that is selected without the focus', 'changing B;focus B;');
  FTree.NodeSelected[Item('A')] := True;
  Forget;
  FTree.AddToSelection(Item('A'));
  CheckLog('and to be added', 'changing A;focus A;');
  FTree.SelectNodes([Item('A')]);
  Forget;
  FTree.SelectNodes([]);
  AssertEquals('none', '', Selection);
  CheckLog('one change', 'change A;');
end;

{ Breaks when SelectNodes([]), or a set of nodes none of which can be selected, leaves
  something selected, reports it twice or reports nothing. }
procedure TTreeSelectFromCodeTest.TestNoNodesClearsTheSelection;
begin
  MakeLogged(True, True);
  FTree.SelectNodes([Item('A1'), Item('B')]);
  FTree.Expanded[Item('A')] := False;
  Forget;
  FTree.SelectNodes([]);
  AssertEquals('none selected', '', Selection);
  AssertEquals(0, FTree.SelectedCount);
  CheckLog('one report', 'selection 0;');
  Forget;
  FTree.SelectNodes([]);
  CheckLog('again: nothing', '');
  FTree.SelectNodes([Item('B')]);
  FTree.SelectNodes([nil]);
  AssertEquals('none that can be selected', '', Selection);
end;

{ Breaks when msSiblingOnly is not kept to, or a set it cuts down is not known again. }
procedure TTreeSelectFromCodeTest.TestSiblingOnly;
begin
  MakeLogged(True, True);
  FTree.MultiSelectStyle := TyTreeDefaultMultiSelectStyle + [msSiblingOnly];
  FTree.SelectNodes([Item('A1'), Item('B'), Item('C')]);
  AssertEquals('the siblings of the last', 'B,C', Selection);
  Forget;
  FTree.SelectNodes([Item('A1'), Item('B'), Item('C')]);
  CheckLog('the same set', '');
  FTree.AddToSelection(Item('A2'));
  AssertEquals('as a Ctrl+click: the others go', 'A2', Selection);
end;

{ Inside BeginUpdate / EndUpdate the selection is written and reported at once and painted at
  the end, once; it follows its items to the nodes the batch makes. }
procedure TTreeSelectFromCodeTest.TestInAnUpdateBatch;
var
  z: TTyTreeNodeItem;
begin
  MakeLogged(False, True);
  FTree.BeginUpdate;
  try
    z := FTree.Items.AddFirst(nil, 'Z');
    AssertNull('precondition: no node yet', z.Node);
    FTree.AddToSelection(z.Node);
    FTree.SelectNodes([Item('A'), Item('B')]);
    FTree.AddToSelection(Item('C'));
    AssertEquals('reported at once', 'changing B;focus B;selection 2;changing C;focus C;selection 3;',
      FLog);
    AssertEquals('not painted yet', 0, FTree.Invalidations);
  finally
    FTree.EndUpdate;
  end;
  AssertEquals('painted once', 1, FTree.Invalidations);
  AssertNotNull('precondition: the nodes were made again', z.Node);
  AssertEquals('the selection followed its items', 'A,B,C', Selection);
  AssertEquals(3, FTree.SelectedCount);
  AssertTrue('and the focus', FTree.FocusedNode = Item('C'));
  Click('B', [ssShift]);
  AssertEquals('and the start of a range', 'B,C', Selection);
end;

procedure TTreeSelectFromCodeTest.TestInTheVirtualMode;
var
  a: array[0..4] of PTyTreeNode;
  i: Integer;
begin
  FTree.OnGetText := @VirtualText;
  FTree.RootNodeCount := 5;
  a[0] := FTree.GetFirst;
  for i := 1 to 4 do a[i] := a[i - 1]^.NextSibling;
  FTree.Options := FTree.Options + [toMultiSelect];
  FTree.OnSelectionChanged := @LogSel;
  FTree.OnFocusChanged := @LogFocus;
  Forget;
  FTree.SelectNodes([a[1], a[3]]);
  FTree.AddToSelection(a[4]);
  CheckLog('two reports', 'focus N3;selection 2;focus N4;selection 3;');
  for i := 0 to 4 do
    AssertEquals('node ' + IntToStr(i), i in [1, 3, 4], FTree.NodeSelected[a[i]]);
end;

{ NodeSelected[] is not a way to select several, and still takes one out. }
procedure TTreeSelectFromCodeTest.TestNodeSelectedKeepsItsMeaning;
begin
  MakeLogged(False, True);
  FTree.NodeSelected[Item('A')] := True;
  FTree.NodeSelected[Item('B')] := True;
  AssertEquals('the second in the place of the first', 'B', Selection);
  FTree.SelectNodes([Item('A'), Item('B')]);
  FTree.NodeSelected[Item('B')] := False;
  AssertEquals('one taken out', 'A', Selection);
  AssertEquals(1, FTree.SelectedCount);
  FTree.SelectNodes([Item('B')]);
  FTree.SelectNodes([Item('C')]);
  FTree.NodeSelected[Item('B')] := True;
  AssertEquals('one that a set has let go can be selected again', 'B', Selection);
end;

{ ── #724 one node in the place of a multi-selection ───────────────────────── }

{ Breaks when any of the others stays selected, one in a collapsed branch included, when the
  node was the first one selected (which did nothing at all) or one of the later ones, or when
  the change is asked about or reported more than once. }
procedure TTreeSelectFromCodeTest.TestNodeSelectedLeavesThatNodeAlone;

  procedure Check(const AWhat, ANode: string);
  begin
    FTree.Expanded[Item('A')] := True;
    FTree.SelectNodes([Item('B'), Item('A1'), Item('C')]);
    AssertEquals(AWhat + ': precondition', 'A1,B,C', Selection);
    FTree.Expanded[Item('A')] := False;
    Forget;
    FTree.NodeSelected[Item(ANode)] := True;
    AssertEquals(AWhat, ANode, Selection);
    AssertEquals(AWhat + ': counted', 1, FTree.SelectedCount);
    CheckLog(AWhat, Format('changing %s;change %s;', [ANode, ANode]));
  end;

begin
  MakeLogged(True, True);
  Check('another node', 'A');
  Check('the first one selected', 'B');
  Check('the last one, which has the focus', 'C');
  Check('one in a collapsed branch', 'A1');
  { the first one selected taken out: what is left is known only by looking }
  FTree.SelectNodes([Item('A'), Item('B'), Item('C')]);
  FTree.NodeSelected[Item('A')] := False;
  AssertEquals('precondition', 'B,C', Selection);
  FTree.NodeSelected[Item('A')] := True;
  AssertEquals('A', Selection);
  AssertEquals(1, FTree.SelectedCount);
end;

{ Breaks when a node that is the whole selection already is asked about or reported again. }
procedure TTreeSelectFromCodeTest.TestNodeSelectedOfTheOnlyOneIsNoChange;
begin
  MakeLogged(False, True);
  FTree.SelectNodes([Item('A')]);
  Forget;
  FTree.NodeSelected[Item('A')] := True;
  CheckLog('selected as one', '');
  FTree.SelectNodes([Item('A'), Item('B')]);
  FTree.NodeSelected[Item('A')] := False;
  Forget;
  FTree.NodeSelected[Item('B')] := True;
  CheckLog('left as the only one', '');
  AssertEquals('B', Selection);
  Forget;
  FTree.NodeSelected[Item('C')] := True;
  AssertEquals('and it goes for the next', 'C', Selection);
  CheckLog('and it goes for the next', 'changing C;change C;');
  AssertEquals(1, FTree.SelectedCount);
end;

procedure TTreeSelectFromCodeTest.TestNodeSelectedRefusedReleasesNothing;
begin
  MakeLogged(False, True);
  FTree.SelectNodes([Item('A'), Item('B')]);
  FTree.OnChanging := @RefuseChange;
  Forget;
  FTree.NodeSelected[Item('C')] := True;
  CheckLog('refused', '');
  AssertEquals('A,B', Selection);
  AssertEquals('asked once', 1, FRefused);
  FTree.Selected := Item('C');
  CheckLog('Selected refused', '');
  AssertEquals('the same', 'A,B', Selection);
  AssertEquals('asked once', 2, FRefused);
  FTree.Selected := Item('B');
  AssertEquals('the focused one alone refused', 'A,B', Selection);
  AssertEquals('asked once', 3, FRefused);
end;

{ FocusedNode := N selects N, and is a plain move: it leaves N alone, as the arrow keys do.
  The node that has the focus already does not move, and the selection stays. }
procedure TTreeSelectFromCodeTest.TestFocusingANodeLeavesItAlone;
begin
  MakeLogged(False, True);
  FTree.SelectNodes([Item('A'), Item('B')]);
  Forget;
  FTree.FocusedNode := Item('B');
  CheckLog('it has the focus', '');
  AssertEquals('A,B', Selection);
  FTree.FocusedNode := Item('A');
  AssertEquals('one of them', 'A', Selection);
  CheckLog('one change', 'changing A;change A;focus A;');
  FTree.SelectNodes([Item('A'), Item('B')]);
  Forget;
  FTree.FocusedNode := Item('C');
  AssertEquals('another', 'C', Selection);
  CheckLog('one change', 'changing C;change C;focus C;');
  { #166: focusing the focused node selects it again when it was taken out }
  FTree.SelectNodes([Item('A'), Item('B'), Item('C')]);
  FTree.NodeSelected[Item('C')] := False;
  Forget;
  FTree.FocusedNode := Item('C');
  AssertEquals('alone', 'C', Selection);
  AssertEquals(1, FTree.SelectedCount);
  CheckLog('one change', 'changing C;change C;');
end;

{ Breaks when Selected := N asks or reports twice after a multi-selection: the old one going and
  the new one coming. }
procedure TTreeSelectFromCodeTest.TestSelectedLeavesThatNodeAlone;
begin
  MakeLogged(False, True);
  FTree.SelectNodes([Item('A'), Item('B')]);
  Forget;
  FTree.Selected := Item('C');
  AssertEquals('another', 'C', Selection);
  CheckLog('one change', 'changing C;change C;focus C;');
  FTree.SelectNodes([Item('A'), Item('B')]);
  Forget;
  FTree.Selected := Item('B');
  AssertEquals('the one with the focus', 'B', Selection);
  CheckLog('one change', 'changing B;change B;');
  Forget;
  FTree.Selected := Item('B');
  CheckLog('again', '');
end;

procedure TTreeSelectFromCodeTest.MadeSelected(Sender: TTyCustomTreeView;
  ParentNode, Node: PTyTreeNode; var InitStates: TTyNodeInitStates);
begin
  if Sender.GetNodeLevel(Node) = 1 then InitStates := InitStates + [ivsSelected]
  else if Node^.Index = 3 then InitStates := InitStates + [ivsSelected];
end;

procedure TTreeSelectFromCodeTest.MakeVirtual(AMulti: Boolean; out A: TNodes);
var
  i: Integer;
begin
  FTree.OnGetText := @VirtualText;
  FTree.OnInitNode := @MadeSelected;
  if AMulti then FTree.Options := FTree.Options + [toMultiSelect];
  FTree.RootNodeCount := 5;
  A[0] := FTree.GetFirst;
  for i := 1 to 4 do A[i] := A[i - 1]^.NextSibling;
  FTree.OnSelectionChanged := @LogSel;
  FTree.OnChange := @LogChange;
  FTree.OnFocusChanged := @LogFocus;
  FTree.OnChanging := @LogChanging;
end;

{ A virtual tree makes a node as it comes into view. Breaks when one it makes selected (ivsSelected)
  releases what the user has selected. }
procedure TTreeSelectFromCodeTest.TestANodeMadeSelectedJoinsTheOthers;
var
  a: TNodes;
begin
  MakeVirtual(True, a);
  FTree.SelectNodes([a[0], a[1]]);
  Forget;
  FTree.InitNode(a[3]);
  AssertEquals('all three', 3, FTree.SelectedCount);
  AssertTrue(FTree.NodeSelected[a[0]] and FTree.NodeSelected[a[1]] and FTree.NodeSelected[a[3]]);
  AssertTrue('the focus stays', FTree.FocusedNode = a[1]);
  CheckLog('one change, as before', 'changing N3;change N3;');
  FTree.InitNode(FTree.AddChild(a[0]));
  AssertEquals('one of another level too', 4, FTree.SelectedCount);
end;

{ With msSiblingOnly the selection holds siblings only: one of another level stays out. }
procedure TTreeSelectFromCodeTest.TestANodeMadeSelectedIsNoStrangerAmongSiblings;
var
  a: TNodes;
  child: PTyTreeNode;
  walks: Cardinal;
begin
  MakeVirtual(True, a);
  FTree.MultiSelectStyle := TyTreeDefaultMultiSelectStyle + [msSiblingOnly];
  FTree.SelectNodes([a[0], a[1]]);
  child := FTree.AddChild(a[0]);
  Forget;
  FTree.InitNode(child);
  AssertFalse('a child of one', FTree.NodeSelected[child]);
  AssertEquals(2, FTree.SelectedCount);
  CheckLog('nothing', '');
  FTree.InitNode(a[3]);
  AssertEquals('a sibling joins', 3, FTree.SelectedCount);
  { and with the first one selected taken out }
  FTree.NodeSelected[a[0]] := False;
  child := FTree.AddChild(a[1]);
  FTree.InitNode(child);
  AssertFalse('a child of another', FTree.NodeSelected[child]);
  FTree.ClearSelection;
  walks := FTree.XSelectionWalks;
  child := FTree.AddChild(a[2]);
  FTree.InitNode(child);
  AssertTrue('into an empty selection any may come', FTree.NodeSelected[child]);
  AssertEquals('without looking through the tree', 0, Integer(FTree.XSelectionWalks - walks));
  { the one there is, out of sight and no longer the first one }
  FTree.AddToSelection(FTree.AddChild(a[2]));
  FTree.NodeSelected[child] := False;
  AssertFalse('precondition: a collapsed branch', FTree.Expanded[a[2]]);
  AssertEquals('precondition', 1, FTree.SelectedCount);
  child := FTree.AddChild(a[4]);
  FTree.InitNode(child);
  AssertFalse('no sibling of it', FTree.NodeSelected[child]);
end;

procedure TTreeSelectFromCodeTest.TestInASingleSelectTreeItTakesThePlace;
var
  a: TNodes;
begin
  MakeVirtual(False, a);
  FTree.NodeSelected[a[0]] := True;
  Forget;
  FTree.InitNode(a[3]);
  AssertEquals('one selected', 1, FTree.SelectedCount);
  AssertTrue('the one made last, as before', FTree.NodeSelected[a[3]]);
  CheckLog('one change', 'changing N3;change N3;');
end;

{ Breaks when selecting a node walks the tree each time: a loop over its nodes would take the
  square of their number. }
procedure TTreeSelectFromCodeTest.TestOneAfterTheOtherWalksTheTreeOnce;
var
  walks: Cardinal;
  nd: PTyTreeNode;
  i: Integer;
begin
  MakeLogged(False, True);
  FTree.BeginUpdate;
  for i := 1 to 200 do FTree.Items.AddChild(nil, 'x');
  FTree.EndUpdate;
  FTree.SelectNodes([Item('A'), Item('B'), Item('C')]);
  walks := FTree.XSelectionWalks;
  nd := FTree.GetFirst;
  while nd <> nil do
  begin
    FTree.NodeSelected[nd] := True;
    nd := nd^.NextSibling;
  end;
  AssertEquals('one selected', 1, FTree.SelectedCount);
  AssertEquals('walked for the multi-selection only', 1, Integer(FTree.XSelectionWalks - walks));
end;

{ ── #718 a column fitted to its content ───────────────────────────────────── }

const
  WIDE = 'The widest text of them all';

procedure TTreeAutoFitTest.TextOf(Sender: TTyCustomTreeView; Node: PTyTreeNode; Column: Integer;
  TextType: TTyVSTTextType; var CellText: string);
begin
  Inc(FAsked);
  FFar := Max(FFar, Integer(Node^.Index));
  if Column = 0 then CellText := 'Node ' + IntToStr(Node^.Index)
  else if Node^.Index = 2 then CellText := WIDE
  else CellText := 'text';
end;

procedure TTreeAutoFitTest.ManyText(Sender: TTyCustomTreeView; Node: PTyTreeNode; Column: Integer;
  TextType: TTyVSTTextType; var CellText: string);
begin
  Inc(FAsked);
  FFar := Max(FFar, Integer(Node^.Index));
  CellText := 'row ' + IntToStr(Node^.Index);
  if Node^.Index = 7000 then CellText := CellText + ' ' + WIDE;
end;

procedure TTreeAutoFitTest.InitOpen(Sender: TTyCustomTreeView; ParentNode, Node: PTyTreeNode;
  var InitStates: TTyNodeInitStates);
begin
  if (Node^.Index = 3) and (Sender.GetNodeLevel(Node) = 0) then
    InitStates := InitStates + [ivsHasChildren, ivsExpanded];
end;

procedure TTreeAutoFitTest.InitAllOpen(Sender: TTyCustomTreeView; ParentNode, Node: PTyTreeNode;
  var InitStates: TTyNodeInitStates);
begin
  Inc(FMade);
  if Sender.GetNodeLevel(Node) = 0 then InitStates := InitStates + [ivsHasChildren, ivsExpanded];
end;

procedure TTreeAutoFitTest.ManyKids(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  var ChildCount: Cardinal);
begin
  ChildCount := 200;
end;

procedure TTreeAutoFitTest.TwoKids(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  var ChildCount: Cardinal);
begin
  ChildCount := 3;   { the third is Index 2: the wide one }
end;

procedure TTreeAutoFitTest.BoldSecond(Sender: TTyCustomTreeView; const TargetCanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; TextType: TTyVSTTextType);
begin
  if FBold and (Node^.Index = 1) then
  begin
    TargetCanvas.Font.Style := [fsBold];
    TargetCanvas.Font.Size := 14;
  end;
end;

procedure TTreeAutoFitTest.Resized(Sender: TTyCustomTreeView; Column: Integer);
begin
  Inc(FResized);
end;

procedure TTreeAutoFitTest.HeaderClicked(Sender: TTyCustomTreeView; Column: Integer);
begin
  Inc(FClicks);
end;

procedure TTreeInkBase.Columns(const AWidths: array of Integer);
var
  i: Integer;
begin
  for i := 0 to High(AWidths) do
    with FTree.Header.Columns.Add do
    begin
      Text := 'C' + IntToStr(i);
      Width := AWidths[i];
    end;
end;

function TTreeInkBase.Ink(ACol, AW: Integer): Integer;
var
  bmp: TBGRABitmap;
  r: TRect;
  x, y, was, ppi: Integer;
  p: TBGRAPixel;
begin
  Result := 0;
  ppi := FTree.Font.PixelsPerInch;
  was := FTree.Header.Columns[ACol].Width;
  FTree.Header.Columns[ACol].Width := AW;
  bmp := FTree.XRenderAt(ppi);
  try
    AssertTrue('precondition: a row on screen', FTree.GetCellRect(FTree.GetFirst, ACol, r));
    { off the line between two header sections, which is not ink }
    for y := 0 to bmp.Height - 1 do
      for x := Max(0, r.Left + 1) to Min(bmp.Width, r.Right - 1) - 1 do
      begin
        p := bmp.GetPixel(x, y);
        if (p.red < 120) and (p.green < 120) and (p.blue < 120) then Inc(Result);
      end;
  finally
    bmp.Free;
  end;
  FTree.Header.Columns[ACol].Width := was;
end;

procedure TTreeAutoFitTest.CheckFits(const AWhat: string; ACol: Integer);
var
  w, whole: Integer;
begin
  w := FTree.Header.Columns[ACol].Width;
  whole := Ink(ACol, w + 80);
  AssertTrue(AWhat + ': precondition: there is text', whole > 0);
  AssertEquals(AWhat + ': nothing is cut', whole, Ink(ACol, w));
  AssertTrue(AWhat + ': and no wider than that takes', whole <> Ink(ACol, w - 1));
end;

procedure TTreeAutoFitTest.DoubleClickLine(ACol: Integer);
var
  x, y, c: Integer;
  part: TTyTreeHitPart;
  r: TRect;
begin
  AssertTrue(FTree.GetCellRect(FTree.GetFirst, ACol, r));
  x := r.Right - 1;
  y := 5;
  AssertTrue('precondition: in the header', FTree.GetHeaderHitAt(x, y, part, c));
  FTree.XMouseDown(mbLeft, [ssLeft], x, y);
  FTree.XMouseUp(mbLeft, [], x, y);
  FTree.XMouseDown(mbLeft, [ssLeft, ssDouble], x, y);
  FTree.XDblClick;
  FTree.XMouseUp(mbLeft, [], x, y);
end;

procedure TTreeAutoFitTest.TestAColumnIsAsWideAsItsWidestText;
begin
  Columns([60, 60]);
  FTree.OnGetTextWithType := @TextOf;
  FTree.OnColumnResized := @Resized;
  FTree.RootNodeCount := 4;
  FTree.AutoFitColumn(1);
  CheckFits('wider', 1);
  AssertTrue('precondition: it was the text that made it', FTree.Header.Columns[1].Width > 100);
  AssertEquals('the other column stays', 60, FTree.Header.Columns[0].Width);
  FTree.Header.Columns[1].Width := 400;
  FTree.AutoFitColumn(1);
  CheckFits('and narrower again', 1);
  AssertEquals('OnColumnResized is the user''s', 0, FResized);
end;

{ Breaks when the indent, the check box, the state image or the image is not counted, or an
  image wider than the indent (#706) is counted as wide as that. The deepest row is the
  widest though its text is not the longest. }
procedure TTreeAutoFitTest.TestTheMainColumnCountsWhatIsBeforeTheText;
var
  a, b: TTyTreeNodeItem;
  big: TImageList;
  w: Integer;
begin
  Columns([60, 60]);
  FTree.ShowRoot := True;
  FTree.Options := FTree.Options + [toCheckSupport];
  a := FTree.Items.AddChild(nil, 'The longest text');
  b := FTree.Items.AddChild(a, 'Second');
  b := FTree.Items.AddChild(b, 'A deeper one');
  FTree.FullExpand;
  FTree.AutoFitColumn(0);
  CheckFits('the indent', 0);
  w := FTree.Header.Columns[0].Width;

  b.CheckType := ctCheckBox;
  FTree.AutoFitColumn(0);
  AssertEquals('the check box', w + 16, FTree.Header.Columns[0].Width);
  FTree.StateImages := FStates;
  b.StateIndex := 0;
  FTree.AutoFitColumn(0);
  AssertEquals('the state image', w + 16 + ICON, FTree.Header.Columns[0].Width);
  big := MakeListOf([RGBToColor(255, 0, 0)], 24);
  try
    FTree.Images := big;
    FTree.AutoFitColumn(0);
    AssertEquals('the image, and the gap between the two', w + 16 + ICON + 2 + 24,
      FTree.Header.Columns[0].Width);
    CheckFits('all of it', 0);
  finally
    FTree.Images := nil;
    big.Free;
  end;
end;

procedure TTreeAutoFitTest.TestMirroredItIsAsWide;
var
  w: Integer;
begin
  Columns([60, 60]);
  FTree.Options := FTree.Options + [toCheckSupport];
  FTree.Images := FRed;
  FTree.Items.AddChild(FTree.Items.AddChild(nil, 'One'), 'Deeper').CheckType := ctCheckBox;
  FTree.FullExpand;
  FTree.AutoFitColumn(0);
  w := FTree.Header.Columns[0].Width;
  AssertTrue('precondition: fitted', w > 70);
  FTree.BiDiMode := bdRightToLeft;
  FTree.Header.Columns[0].Width := 60;
  FTree.AutoFitColumn(0);
  AssertEquals('as wide as left to right', w, FTree.Header.Columns[0].Width);
end;

{ Breaks when the device width is rounded down to a logical one that scales back narrower. }
procedure TTreeAutoFitTest.TestAt150;
var
  i: Integer;
begin
  FTree.Font.PixelsPerInch := 144;
  Columns([60, 60]);
  FTree.Items.AddChild(nil, 'x');
  for i := 1 to 6 do
  begin
    FTree.Items[0].Text := Copy('Alphabetical', 1, 5 + i);
    FTree.AutoFitColumn(0);
    CheckFits(FTree.Items[0].Text, 0);
  end;
end;

{ On a canvas of two device pixels to the unit the painter draws the text at twice the size, and
  cuts it by its width there, which is not twice the width at one time. Breaks when the text is
  measured at one time the size, or half a unit is dropped. }
procedure TTreeAutoFitTest.TestOnARetinaWindow;
var
  bmp: TBGRABitmap;
  st: TTyStyleSet;
  sz, i, w, once, twice, differ, odd: Integer;
  t: string;
begin
  Columns([60, 60]);
  FTree.Header.Options := FTree.Header.Options - [hoVisible];
  EveryCellSays('x', 1);
  differ := 0;
  odd := 0;
  bmp := TBGRABitmap.Create(1, 1);
  TyForceDeviceScaleForTest(2, True);
  try
    for sz := 8 to 14 do
    begin
      FCtl.LoadThemeCss(THEME_CSS + ' TyTreeNode { font-size: ' + IntToStr(sz) + 'px; }');
      st := FTree.XNodeStyle;
      for i := 5 to 14 do
      begin
        t := Copy('The quick brown fox', 1, i);
        TyConfigureTextFont(bmp, st.FontName, FTree.ResolveFontSize(st), st.FontWeight, 96);
        once := bmp.TextSize(t).cx;
        TyConfigureTextFont(bmp, st.FontName, FTree.ResolveFontSize(st), st.FontWeight, 192);
        twice := bmp.TextSize(t).cx;
        if (twice + 1) div 2 <> once then Inc(differ);
        if twice mod 2 = 1 then Inc(odd);
        FSame := t;
        FTree.AutoFitColumn(1);
        w := FTree.Header.Columns[1].Width - 8;   { less the cell's two pads }
        AssertEquals(Format('size %d, "%s" is whole', [sz, t]), t, TyEllipsisFit(bmp, t, w * 2));
        AssertTrue(Format('size %d, "%s" has nothing to spare', [sz, t]),
          TyEllipsisFit(bmp, t, (w - 1) * 2) <> t);
      end;
    end;
    AssertTrue('precondition: measuring at one time is another width', differ > 0);
    AssertTrue('precondition: some end in the middle of a unit', odd > 0);
  finally
    TyForceDeviceScaleForTest(0, False);
    bmp.Free;
  end;
end;

{ Breaks when a row under a collapsed node, or a hidden one, is measured -- or a row that is
  scrolled out of view is not. }
procedure TTreeAutoFitTest.TestOnlyTheRowsThatShow;
var
  a: TTyTreeNodeItem;
  w, i: Integer;
begin
  Columns([60, 60]);
  a := FTree.Items.AddChild(nil, 'A');
  FTree.Items.AddChild(a, WIDE);
  FTree.AutoFitColumn(0);
  w := FTree.Header.Columns[0].Width;
  AssertTrue('a collapsed branch is not counted', w < 60);
  FTree.Expanded[a.Node] := True;
  FTree.AutoFitColumn(0);
  AssertTrue('an open one is', FTree.Header.Columns[0].Width > 100);
  FTree.NodeVisible[FTree.Items[1].Node] := False;
  FTree.AutoFitColumn(0);
  AssertEquals('a hidden node is not', w, FTree.Header.Columns[0].Width);
  for i := 1 to 30 do FTree.Items.AddChild(nil, 'x');
  FTree.Items.AddChild(nil, WIDE);
  FTree.AutoFitColumn(0);
  AssertTrue('one to scroll to is', FTree.Header.Columns[0].Width > 100);
end;

{ Breaks when the title is not counted, or without the room its image and the sort mark take
  from it; when the width changes with the column the tree is sorted on; and when the title of
  a header that is not shown is counted. }
procedure TTreeAutoFitTest.TestTheTitleItsImageAndTheSortMark;
var
  w: Integer;
begin
  Columns([60, 60]);
  FTree.Items.AddChild(nil, 'x');
  FTree.Header.Columns[1].Text := 'Quite a long title';
  FTree.Header.Options := FTree.Header.Options - [hoShowSortGlyphs];
  FTree.AutoFitColumn(1);
  CheckFits('the title', 1);
  w := FTree.Header.Columns[1].Width;
  FTree.Header.Options := FTree.Header.Options + [hoShowSortGlyphs];
  FTree.AutoFitColumn(1);
  AssertEquals('the sort mark''s place', w + 10, FTree.Header.Columns[1].Width);
  FTree.Header.SortColumn := 1;
  FTree.AutoFitColumn(1);
  AssertEquals('sorted on it, the same', w + 10, FTree.Header.Columns[1].Width);
  CheckFits('the title beside the sort mark', 1);
  FTree.Header.Images := FRed;
  FTree.Header.Columns[1].ImageIndex := 0;
  FTree.AutoFitColumn(1);
  AssertEquals('its image and the gap after it', w + 10 + 16 + 4, FTree.Header.Columns[1].Width);
  CheckFits('the title after its image', 1);
  FTree.Header.Options := FTree.Header.Options - [hoVisible];
  FTree.AutoFitColumn(1);
  AssertTrue('no header: the rows alone', FTree.Header.Columns[1].Width < 40);
  FTree.Header.Images := nil;
end;

{ Breaks when the title is measured in the font of the rows or of the tree. }
procedure TTreeAutoFitTest.TestATitleInAFontOfItsOwn;
var
  w: Integer;
begin
  Columns([60, 60]);
  FTree.Items.AddChild(nil, 'x');
  FTree.Header.Columns[1].Text := 'Quite a long title';
  FTree.AutoFitColumn(1);
  w := FTree.Header.Columns[1].Width;
  FCtl.LoadThemeCss(THEME_CSS
    + ' TyTreeHeaderSection { color: #000000; font-size: 16px; font-weight: 700; }');
  FTree.AutoFitColumn(1);
  AssertTrue('a bigger title', FTree.Header.Columns[1].Width > w);
  FTree.Header.Options := FTree.Header.Options - [hoShowSortGlyphs];
  FTree.AutoFitColumn(1);
  CheckFits('the title', 1);
end;

procedure TTreeAutoFitTest.TestTheColumnsLimitsHold;
begin
  Columns([60, 60]);
  FTree.Items.AddChild(nil, WIDE);
  FTree.Header.Columns[0].MaxWidth := 90;
  FTree.AutoFitColumn(0);
  AssertEquals('MaxWidth', 90, FTree.Header.Columns[0].Width);
  FTree.Items[0].Text := 'x';
  FTree.Header.Columns[0].MinWidth := 70;
  FTree.AutoFitColumn(0);
  AssertEquals('MinWidth', 70, FTree.Header.Columns[0].Width);
end;

{ Breaks when the text is measured in the theme's font although OnPaintText draws it in another. }
procedure TTreeAutoFitTest.TestARowInAFontOfItsOwn;
var
  w: Integer;
begin
  Columns([60, 60]);
  FTree.Items.AddChild(nil, 'Alphabet');
  FTree.Items.AddChild(nil, 'Alphabet');
  FTree.AutoFitColumn(0);
  w := FTree.Header.Columns[0].Width;
  FBold := True;
  FTree.OnPaintText := @BoldSecond;
  FTree.AutoFitColumn(0);
  AssertTrue('the bigger row counts', FTree.Header.Columns[0].Width > w);
  CheckFits('in its own font', 0);
end;

{ A row shows the first line and '...' of such a text; that is what is fitted. }
procedure TTreeAutoFitTest.TestATextOfSeveralLines;
begin
  Columns([60, 60]);
  FTree.Items.AddChild(nil, 'First line' + LineEnding + 'and a second one that is longer');
  FTree.AutoFitColumn(0);
  CheckFits('the first line', 0);
end;

{ Breaks when a batch's new items, which have no nodes yet, are left out. }
procedure TTreeAutoFitTest.TestItemsAddedInABatchCount;
var
  w: Integer;
begin
  Columns([60, 60]);
  FTree.Items.AddChild(nil, WIDE);
  FTree.AutoFitColumn(0);
  w := FTree.Header.Columns[0].Width;
  AssertTrue('precondition: fitted', w > 100);
  FTree.Items.Clear;
  FTree.Items.AddChild(nil, 'x');
  FTree.BeginUpdate;
  try
    FTree.Items.AddChild(nil, WIDE);
    FTree.AutoFitColumn(0);
  finally
    FTree.EndUpdate;
  end;
  AssertEquals('the new one counts', w, FTree.Header.Columns[0].Width);
end;

{ Breaks when rows out of view are not made and asked for, a row that opens as it is made
  without its children. }
procedure TTreeAutoFitTest.TestAVirtualTreeIsAskedForEveryRowOfAFew;
begin
  Columns([60, 60]);
  FTree.OnGetTextWithType := @ManyText;
  FTree.RootNodeCount := TyTvAutoFitVirtual;
  FFar := 0;
  FTree.AutoFitColumn(1);
  AssertEquals('to the last one', TyTvAutoFitVirtual - 1, FFar);
  FTree.RootNodeCount := TyTvAutoFitVirtual + 1;
  FFar := 0;
  FTree.AutoFitColumn(1);
  AssertTrue('one more: those in view', (FFar > 5) and (FFar < 20));
  FTree.OnGetTextWithType := @TextOf;
  FTree.RootNodeCount := 0;
  FTree.OnInitNode := @InitOpen;
  FTree.OnInitChildren := @TwoKids;
  FTree.Header.Columns[0].Width := 60;
  FTree.RootNodeCount := 500;
  FTree.AutoFitColumn(1);
  AssertTrue('precondition: a row opened as it was made',
    nsExpanded in FTree.GetFirst^.NextSibling^.NextSibling^.NextSibling^.States);
  AssertTrue('with its children', FTree.Header.Columns[1].Width > 100);
end;

{ 900 rows are few enough to make them all, but each opens as it is made, with 200 children:
  breaks when the count of the closed rows is trusted, and 180 000 nodes are made. }
procedure TTreeAutoFitTest.TestRowsThatOpenAsTheyAreMadeCountToo;
begin
  Columns([60, 60]);
  FTree.OnGetTextWithType := @ManyText;
  FTree.OnInitNode := @InitAllOpen;
  FTree.OnInitChildren := @ManyKids;
  FTree.RootNodeCount := 900;
  FTree.AutoFitColumn(1);
  AssertTrue('a limit''s worth and the rows in view, not all: ' + IntToStr(FMade),
    (FMade >= TyTvAutoFitVirtual) and (FMade <= TyTvAutoFitVirtual + 20));
end;

{ The last of as many items as the limit counts though it is out of view, one more and it does
  not. }
procedure TTreeAutoFitTest.TestAsManyItemsAsTheLimit;
var
  i: Integer;
begin
  Columns([60, 60]);
  FTree.BeginUpdate;
  for i := 2 to TyTvAutoFitItems do FTree.Items.AddChild(nil, 'x');
  FTree.Items.AddChild(nil, WIDE);
  FTree.EndUpdate;
  FTree.AutoFitColumn(0);
  AssertTrue('every item', FTree.Header.Columns[0].Width > 100);
  FTree.Items.AddFirst(nil, 'x');
  FTree.AutoFitColumn(0);
  AssertTrue('those in view', FTree.Header.Columns[0].Width < 60);
end;

{ Breaks when all of a hundred thousand rows are asked for, or none, or not the ones in view. }
procedure TTreeAutoFitTest.TestAVirtualTreeWithManyRowsIsAskedForThoseInView;
var
  w: Integer;
begin
  Columns([60, 60]);
  FTree.OnGetTextWithType := @ManyText;
  FTree.RootNodeCount := 100000;
  FTree.XRender.Free;
  FAsked := 0;
  FTree.AutoFitColumn(1);
  AssertTrue('some, one screen of them: ' + IntToStr(FAsked), (FAsked >= 5) and (FAsked <= 15));
  w := FTree.Header.Columns[1].Width;
  AssertTrue('fitted to them', w < 100);
  FTree.ScrolledTop := 6998 * 20;
  FTree.AutoFitColumn(1);
  AssertTrue('and to the wide one once it is in view', FTree.Header.Columns[1].Width > w + 40);
end;

{ Breaks when the double click does not fit the column, sorts the tree, is reported as a header
  click, starts a drag that the release or a move would go on with, or toggles a node. }
procedure TTreeAutoFitTest.TestADoubleClickOnTheLineFits;
var
  w: Integer;
begin
  Columns([60, 60]);
  FTree.Items.AddChild(FTree.Items.AddChild(nil, WIDE), 'x');
  FTree.AutoFitColumn(0);
  w := FTree.Header.Columns[0].Width;
  AssertTrue('precondition: fitted', w > 100);
  FTree.Header.Columns[0].Width := 60;
  FTree.OnColumnResized := @Resized;
  FTree.OnHeaderClick := @HeaderClicked;
  FTree.Options := FTree.Options + [toDblClickAutoSize];
  { a click on the node before, which a double click must not act on }
  FTree.XMouseDown(mbLeft, [ssLeft], 10, MidY(N(0)));
  FTree.XMouseUp(mbLeft, [], 10, MidY(N(0)));
  FResized := 0;
  DoubleClickLine(0);
  AssertEquals('fitted', w, FTree.Header.Columns[0].Width);
  AssertEquals('reported by the first press''s release and by the fit', 2, FResized);
  AssertEquals('no header click', 0, FClicks);
  AssertEquals('not sorted', NoColumn, FTree.Header.SortColumn);
  AssertFalse('the node is as it was', FTree.Expanded[N(0)]);
  FTree.XMouseMove([ssLeft], 200, 5);
  AssertEquals('no drag left over', w, FTree.Header.Columns[0].Width);
  DoubleClickLine(0);
  AssertEquals('fitted already: the first press''s alone', 3, FResized);
end;

{ Breaks when toDblClickAutoSize, hoColumnResize or coResizable does not keep it from
  happening. }
procedure TTreeAutoFitTest.TestWithoutTheOptionItDoesNot;
var
  opts: TTyHeaderOptions;
begin
  Columns([60, 60]);
  FTree.Items.AddChild(nil, WIDE);
  DoubleClickLine(0);
  AssertEquals('the option off', 60, FTree.Header.Columns[0].Width);
  FTree.Options := FTree.Options + [toDblClickAutoSize];
  opts := FTree.Header.Options;
  FTree.Header.Options := opts - [hoColumnResize, hoHeaderClickAutoSort];
  DoubleClickLine(0);
  AssertEquals('columns not to be resized', 60, FTree.Header.Columns[0].Width);
  FTree.Header.Options := opts - [hoHeaderClickAutoSort];
  FTree.Header.Columns[0].Options := FTree.Header.Columns[0].Options - [coResizable];
  DoubleClickLine(0);
  AssertEquals('this one not', 60, FTree.Header.Columns[0].Width);
  FTree.Header.Columns[0].Options := FTree.Header.Columns[0].Options + [coResizable];
  DoubleClickLine(0);
  AssertTrue('with all three it does', FTree.Header.Columns[0].Width > 100);
end;

{ Off in a new tree, by a name a form file can hold. }
procedure TTreeAutoFitTest.TestTheOptionIsOffUntilItIsSet;
var
  bin: TMemoryStream;
  txt: TStringStream;
begin
  AssertFalse('off', toDblClickAutoSize in FTree.Options);
  txt := TStringStream.Create('object T: TTyTreeView' + LineEnding
    + '  Options = [toDblClickAutoSize]' + LineEnding + 'end');
  bin := TMemoryStream.Create;
  try
    ObjectTextToBinary(txt, bin);
    bin.Position := 0;
    bin.ReadComponent(FTree);
    AssertTrue('read', FTree.Options = [toDblClickAutoSize]);
  finally
    bin.Free;
    txt.Free;
  end;
end;

procedure TTreeAutoFitTest.TestNoSuchColumn;
begin
  FTree.Items.AddChild(nil, WIDE);
  FTree.AutoFitColumn(0);   { a tree without columns }
  AssertEquals(0, FTree.Header.Columns.Count);
  Columns([60, 60]);
  FTree.AutoFitColumn(-1);
  FTree.AutoFitColumn(2);
  AssertEquals(60, FTree.Header.Columns[0].Width);
  AssertEquals(60, FTree.Header.Columns[1].Width);
end;

{ ── #719 cells that are cut off ────────────────────────────────────────────── }

procedure TTreeCutTextTest.TextOf(Sender: TTyCustomTreeView; Node: PTyTreeNode; Column: Integer;
  TextType: TTyVSTTextType; var CellText: string);
begin
  if Column = 1 then CellText := WIDE else CellText := 'x';
end;

procedure TTreeCutTextTest.BiggerFirst(Sender: TTyCustomTreeView; const TargetCanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; TextType: TTyVSTTextType);
begin
  TargetCanvas.Font.Style := [fsBold];
  TargetCanvas.Font.Size := 13;
end;

procedure TTreeCutTextTest.InitData(Sender: TTyCustomTreeView; ParentNode, Node: PTyTreeNode;
  var InitStates: TTyNodeInitStates);
begin
  PInteger(Sender.GetNodeData(Node))^ := 6;
end;

{ the text the node's data stands for, which OnInitNode writes }
procedure TTreeCutTextTest.DataText(Sender: TTyCustomTreeView; Node: PTyTreeNode; var Text: string);
var
  i: Integer;
begin
  Text := 'x';
  for i := 1 to PInteger(Sender.GetNodeData(Node))^ do Text := Text + WIDE;
end;

procedure TTreeCutTextTest.HintOf(Sender: TTyCustomTreeView; Node: PTyTreeNode; Column: Integer;
  var HintText: string);
begin
  Inc(FAsked);
  if Column = FHintFor then HintText := 'from the event';
end;

procedure TTreeCutTextTest.AskHint(X, Y: Integer; out AText: string; out ARect: TRect);
var
  info: THintInfo;
  msg: TLMessage;
begin
  info := Default(THintInfo);
  info.HintControl := FTree;
  info.CursorPos := Point(X, Y);
  info.HintStr := FTree.Hint;
  info.HideTimeout := Application.HintHidePause
    + Application.HintHidePausePerChar * Length(info.HintStr);
  info.CursorRect := FTree.ClientRect;
  msg := Default(TLMessage);
  msg.Msg := CM_HINTSHOW;
  msg.LParam := PtrInt(@info);
  FTree.Dispatch(msg);
  AText := info.HintStr;
  ARect := info.CursorRect;
  FHideAfter := info.HideTimeout;
end;

function TTreeCutTextTest.LclShowHint: Boolean;
begin
  Result := TControl(FTree).ShowHint;
end;

procedure TTreeCutTextTest.CountedText(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  Column: Integer; TextType: TTyVSTTextType; var CellText: string);
begin
  Inc(FTexts);
  if Column = 1 then CellText := FWide else CellText := 'x';
end;

procedure TTreeCutTextTest.CountedFont(Sender: TTyCustomTreeView; const TargetCanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; TextType: TTyVSTTextType);
begin
  Inc(FFonts);
end;

procedure TTreeCutTextTest.CutTree;
begin
  FWide := WIDE;
  FTree.OnGetTextWithType := @CountedText;
  Columns([100, 60, 100]);
  FTree.RootNodeCount := 3;
  FTree.Options := FTree.Options + [toCutTextHints];
end;

procedure TTreeCutTextTest.Hover(ACol: Integer);
var
  r: TRect;
begin
  AssertTrue('precondition: the cell is on screen', FTree.GetCellRect(FTree.GetFirst, ACol, r));
  FTree.XMouseMove([], r.Left + 10, (r.Top + r.Bottom) div 2);
end;

procedure TTreeCutTextTest.CheckMeasuredAgain(const AWhat: string);
var
  t: Integer;
begin
  t := FTexts;
  Hover(1);
  AssertTrue(AWhat + ': measured again', FTexts > t);
  t := FTexts;
  Hover(1);
  AssertEquals(AWhat + ': and once', t, FTexts);
end;

function TTreeCutTextTest.Written: string;
var
  bin, txt: TMemoryStream;
begin
  bin := TMemoryStream.Create;
  txt := TMemoryStream.Create;
  try
    bin.WriteComponent(FTree);
    bin.Position := 0;
    ObjectBinaryToText(bin, txt);
    SetString(Result, PChar(txt.Memory), txt.Size);
  finally
    txt.Free;
    bin.Free;
  end;
end;

procedure TTreeCutTextTest.CheckRect(const AWhat: string; const AExpected, AGot: TRect);
begin
  AssertEquals(AWhat, Format('%d,%d,%d,%d', [AExpected.Left, AExpected.Top, AExpected.Right,
    AExpected.Bottom]), Format('%d,%d,%d,%d', [AGot.Left, AGot.Top, AGot.Right, AGot.Bottom]));
end;

procedure TTreeCutTextTest.CheckAgrees(const AWhat: string; ACol: Integer);
var
  fit, w, whole: Integer;
  painted, cuts, fits: Boolean;
begin
  FTree.Header.Options := FTree.Header.Options - [hoVisible];   { the rows' ink alone }
  FTree.AutoFitColumn(ACol);
  fit := FTree.Header.Columns[ACol].Width;
  whole := Ink(ACol, fit + 60);
  cuts := False;
  fits := False;
  for w := fit - 8 to fit + 4 do
  begin
    painted := Ink(ACol, w) <> whole;
    FTree.Header.Columns[ACol].Width := w;
    AssertEquals(Format('%s, %d wide', [AWhat, w]), painted, FTree.IsTextCut(FTree.GetFirst, ACol));
    if painted then cuts := True else fits := True;
  end;
  AssertTrue(AWhat + ': precondition: both were seen', cuts and fits);
end;

{ Breaks when the width a text has is not worked out as the paint does: another font (the
  selection's, OnPaintText's), the chrome of the main column left out, or another margin. }
procedure TTreeCutTextTest.TestItAgreesWithThePaint;
begin
  FCtl.LoadThemeCss(THEME_CSS + ' TyTreeNode:selected { font-weight: 700; color: #000000; }');
  Columns([100, 100]);
  FTree.Options := FTree.Options + [toCheckSupport];
  FTree.StateImages := FStates;
  with FTree.Items.AddChild(nil, 'Alphabetical') do
  begin
    CheckType := ctCheckBox;
    StateIndex := 0;
  end;
  CheckAgrees('the main column', 0);
  FTree.HideSelection := False;
  FTree.FocusedNode := N(0);
  CheckAgrees('selected: bold', 0);
  FTree.OnPaintText := @BiggerFirst;
  CheckAgrees('in the font of OnPaintText', 0);
end;

procedure TTreeCutTextTest.TestItAgreesWithThePaintInAnotherColumn;
begin
  FCtl.LoadThemeCss(THEME_CSS + ' TyTreeNode:selected { font-weight: 700; color: #000000; }');
  Columns([100, 100]);
  EveryCellSays('Alphabetical', 1);
  CheckAgrees('another column', 1);
  FTree.HideSelection := False;
  FTree.FocusedNode := FTree.GetFirst;
  CheckAgrees('selected: not on the highlight', 1);
  FTree.Options := FTree.Options + [toFullRowSelect];
  CheckAgrees('the whole row selected', 1);
  FTree.OnPaintText := @BiggerFirst;
  CheckAgrees('in the font of OnPaintText', 1);
end;

procedure TTreeCutTextTest.TestItAgreesWithThePaintAt150AndMirrored;
begin
  FTree.Font.PixelsPerInch := 144;
  FTree.SetBounds(0, 0, 500, 200);
  Columns([100, 100]);
  FTree.Images := FRed;
  EveryCellSays('Alphabetical', 1);
  CheckAgrees('at 150%, the main column', 0);
  CheckAgrees('at 150%, another', 1);
  FTree.BiDiMode := bdRightToLeft;
  CheckAgrees('mirrored, the main column', 0);
  CheckAgrees('mirrored, another', 1);
end;

{ Breaks when a cell counts as cut because the view ends in it, or because it is out of view. }
procedure TTreeCutTextTest.TestTheViewDoesNotCutACell;
var
  last: PTyTreeNode;
begin
  Columns([280, 200, 60]);
  EveryCellSays(WIDE, 1);
  AssertFalse('column 1 begins 20 px before the view ends', FTree.IsTextCut(FTree.GetFirst, 1));
  AssertTrue('column 2, out of view, is too narrow', FTree.IsTextCut(FTree.GetFirst, 2));
  FTree.RootNodeCount := 41;
  last := FTree.GetLastChild(FTree.RootNode);
  AssertFalse('a row out of view', FTree.IsTextCut(last, 0));
  AssertTrue('and there', FTree.IsTextCut(last, 2));
end;

{ Without columns the text has the view to itself: breaks when one that runs out of it at the
  right, or at the left once the tree is scrolled, is not cut, or one that is all there is. }
procedure TTreeCutTextTest.TestWithoutColumnsTheViewDoes;
var
  right: Integer;
begin
  FTree.Items.AddChild(nil, 'short');
  FTree.Items.AddChild(nil, WIDE + ' ' + WIDE + ' ' + WIDE);
  FTree.XRender.Free;
  AssertTrue('precondition: it is wider than the view', FTree.RangeX > FTree.Width);
  AssertFalse('all of it is there', FTree.IsTextCut(N(0), -1));
  AssertTrue('it runs out at the right', FTree.IsTextCut(N(1), -1));
  FTree.ScrolledLeft := FTree.RangeX;
  AssertTrue('precondition: scrolled', FTree.ScrolledLeft > 50);
  AssertTrue('its end shows now, but not its start', FTree.IsTextCut(N(1), -1));
  AssertTrue('nor the short one''s', FTree.IsTextCut(N(0), -1));
  FTree.ScrolledLeft := 0;
  { one pixel decides: the text's right edge at the view's, then one past it }
  FTree.Items.DeleteItem(FTree.Items[1]);
  FTree.XRender.Free;
  right := FTree.RangeX - 4;   { the range has 4 px after the widest text }
  FTree.Width := right;
  AssertFalse('it just fits', FTree.IsTextCut(N(0), -1));
  FTree.Width := right - 1;
  AssertTrue('and now it does not', FTree.IsTextCut(N(0), -1));
end;

{ Right to left the text starts at the view's right edge and runs out at its left. #747:
  scrolled, it moves out at the right (this test pinned that it did not). }
procedure TTreeCutTextTest.TestWithoutColumnsMirrored;
var
  r: TRect;
begin
  FTree.BiDiMode := bdRightToLeft;
  FTree.Items.AddChild(nil, 'short');
  FTree.Items.AddChild(nil, WIDE + ' ' + WIDE + ' ' + WIDE);
  FTree.XRender.Free;
  AssertTrue('precondition: it is wider than the view', FTree.RangeX > FTree.Width);
  AssertFalse('all of it is there', FTree.IsTextCut(N(0), -1));
  AssertTrue('it runs out', FTree.IsTextCut(N(1), -1));
  FTree.ScrolledLeft := 40;
  AssertEquals('precondition: scrolled', 40, FTree.ScrolledLeft);
  AssertTrue(FTree.DisplayRect(N(0), True, r));
  AssertEquals('the short one has moved out at the right', FTree.ContentRect.Right - 2 + 40, r.Right);
  AssertTrue('and its start does not show', FTree.IsTextCut(N(0), -1));
  FTree.ScrolledLeft := FTree.RangeX;
  AssertTrue('the end of the long one shows now, but not its start', FTree.IsTextCut(N(1), -1));
end;

{ Breaks when the text of a row the tree has not made yet is asked for: its data is not there. }
procedure TTreeCutTextTest.TestAVirtualRowIsMadeFirst;
begin
  FTree.NodeDataSize := SizeOf(Integer);
  FTree.OnInitNode := @InitData;
  FTree.OnGetText := @DataText;
  FTree.RootNodeCount := 50;
  AssertTrue('the text its data gives', FTree.IsTextCut(FTree.GetLastChild(FTree.RootNode), -1));
end;

procedure TTreeCutTextTest.TestTextsThatAreNotDrawn;
begin
  AssertFalse('no node', FTree.IsTextCut(nil, -1));
  AssertFalse('the root', FTree.IsTextCut(FTree.RootNode, -1));
  FTree.Items.AddChild(nil, '');
  AssertFalse('no text', FTree.IsTextCut(N(0), -1));
  FTree.Items[0].Text := 'One' + LineEnding + 'two';
  AssertTrue('a second line, which no row shows', FTree.IsTextCut(N(0), -1));
  Columns([200, 20]);
  EveryCellSays(WIDE, 1);
  AssertTrue('precondition', FTree.IsTextCut(FTree.GetFirst, 1));
  FTree.Header.Columns[1].Visible := False;
  AssertFalse('a hidden column', FTree.IsTextCut(FTree.GetFirst, 1));
  AssertFalse('no such column', FTree.IsTextCut(FTree.GetFirst, 2));
  AssertFalse('the main column, as -1', FTree.IsTextCut(FTree.GetFirst, -1));
  FTree.Images := FRed;
  FTree.Header.Columns[0].Width := 12;
  AssertTrue('a column its image fills', FTree.IsTextCut(FTree.GetFirst, -1));
end;

{ Breaks when the option does nothing, when a cell whose text fits shows it, when the hint is
  not all of the text, or when LCL is not told to ask again at the next cell. }
procedure TTreeCutTextTest.TestACutCellShowsItsTextAsTheHint;
var
  t: string;
  r, cell: TRect;
begin
  FTree.Hint := 'the tree';
  FTree.OnGetTextWithType := @TextOf;
  Columns([100, 60, 100]);
  FTree.RootNodeCount := 3;
  AskHint(130, MidY(FTree.GetFirst), t, r);
  AssertEquals('without the option', 'the tree', t);
  CheckRect('over the whole tree', FTree.ClientRect, r);
  FTree.Options := FTree.Options + [toCutTextHints];
  AssertTrue('precondition: cut', FTree.IsTextCut(FTree.GetFirst, 1));
  AskHint(130, MidY(FTree.GetFirst), t, r);
  AssertEquals('all of its text', WIDE, t);
  AssertTrue(FTree.GetCellRect(FTree.GetFirst, 1, cell));
  CheckRect('asked again off the cell', cell, r);
  AskHint(30, MidY(FTree.GetFirst), t, r);
  AssertEquals('a cell whose text fits: the tree''s own', 'the tree', t);
  FTree.Header.Columns[1].Width := 300;
  AskHint(130, MidY(FTree.GetFirst), t, r);
  AssertEquals('wide enough now', 'the tree', t);
  { every line of a text of several, and a tree without columns }
  FTree.Header.Columns.Clear;
  FTree.OnGetTextWithType := nil;
  FTree.RootNodeCount := 0;
  FTree.Items.AddChild(nil, 'One' + LineEnding + 'two');
  AskHint(10, MidY(N(0)), t, r);
  AssertEquals('all the lines', 'One' + LineEnding + 'two', t);
  AssertTrue(FTree.DisplayRect(N(0), False, cell));
  CheckRect('the row', cell, r);
end;

procedure TTreeCutTextTest.TestAHintOfTheNodesOwnWins;
var
  t: string;
  r: TRect;
begin
  FTree.Hint := 'the tree';
  Columns([60, 60]);
  FTree.Items.AddChild(nil, WIDE).Hint := 'about it';
  FTree.Items.AddChild(nil, WIDE);
  AskHint(10, MidY(N(1)), t, r);
  AssertEquals('hints in use, but not the option: no text', 'the tree', t);
  FTree.Options := FTree.Options + [toCutTextHints];
  AskHint(10, MidY(N(1)), t, r);
  AssertEquals('and with it', WIDE, t);
  AskHint(10, MidY(N(0)), t, r);
  AssertEquals('the item''s', 'about it', t);
  FHintFor := 1;
  FTree.Items[0].Hint := '';
  FTree.OnGetHint := @HintOf;
  AskHint(70, MidY(N(0)), t, r);
  AssertEquals('the event''s', 'from the event', t);
  AskHint(10, MidY(N(0)), t, r);
  AssertEquals('where it has none, the text', WIDE, t);
end;

{ Breaks when a run of rows under the tree's own hint takes in a cut one: LCL would not ask
  when the pointer gets there. }
procedure TTreeCutTextTest.TestTheRectOfTheTreesHintEndsAtACutCell;
var
  t: string;
  r, cr: TRect;
  i: Integer;
begin
  FTree.Hint := 'the tree';
  FTree.Options := FTree.Options + [toCutTextHints];
  for i := 0 to 4 do FTree.Items.AddChild(nil, 'x');
  FTree.Items[2].Text := WIDE + WIDE + WIDE;
  cr := FTree.ContentRect;
  AskHint(10, MidY(N(0)), t, r);
  AssertEquals('the tree', t);
  CheckRect('the rows above it', Rect(cr.Left, 0, cr.Right, 40), r);
  AskHint(10, MidY(N(3)), t, r);
  CheckRect('the rows below, and the strip', Rect(cr.Left, 60, cr.Right, cr.Bottom), r);
  { the last row the cut one: the strip under it begins at its end }
  FTree.Items[2].Text := 'x';
  FTree.Items[4].Text := WIDE + WIDE + WIDE;
  AskHint(10, 150, t, r);
  AssertEquals('the tree', t);
  CheckRect('the strip', Rect(cr.Left, 100, cr.Right, cr.Bottom), r);
end;

{ Breaks when the pointer right of the last column is taken to be on the main one. }
procedure TTreeCutTextTest.TestRightOfTheColumnsThereIsNoCell;
var
  t: string;
  r: TRect;
begin
  FTree.Hint := 'the tree';
  FTree.Options := FTree.Options + [toCutTextHints];
  Columns([60, 60]);
  FTree.Items.AddChild(nil, WIDE);
  AssertTrue('precondition: the main column is cut', FTree.IsTextCut(N(0), -1));
  AskHint(200, MidY(N(0)), t, r);
  AssertEquals('the tree', t);
end;

{ LCL asks no control whose ShowHint is off for a hint, so the option would do nothing in a tree
  that does not have it on. Breaks when it is not on over a cut cell, stays on off it, takes
  ParentShowHint along, or lets the hints the application has turned off through. }
procedure TTreeCutTextTest.TestItWorksWithShowHintOff;
var
  t: string;
  r: TRect;
begin
  FTree.Hint := 'the tree';
  FTree.OnGetTextWithType := @TextOf;
  FTree.OnGetHint := @HintOf;
  FHintFor := 1;
  Columns([100, 60, 100]);
  FTree.RootNodeCount := 3;
  AssertTrue('precondition', FTree.ParentShowHint and not FTree.ShowHint);
  FTree.XMouseMove([], 130, MidY(FTree.GetFirst));
  AssertFalse('without the option it stays off', LclShowHint);
  FTree.Options := FTree.Options + [toCutTextHints];
  FTree.XMouseMove([], 30, MidY(FTree.GetFirst));
  AssertFalse('on a cell whose text fits it does', LclShowHint);
  FTree.XMouseMove([], 130, MidY(FTree.GetFirst));
  AssertTrue('on a cut one it is on', LclShowHint);
  FAsked := 0;
  AskHint(130, MidY(FTree.GetFirst), t, r);
  AssertEquals('the text, not the hint of the event', WIDE, t);
  AssertEquals('which is not even asked', 0, FAsked);
  AskHint(30, MidY(FTree.GetFirst), t, r);
  AssertEquals('and off the cell nothing: the tree''s own hint is off', '', t);
  FTree.XMouseMove([], 30, MidY(FTree.GetFirst));
  AssertFalse('off again', LclShowHint);
  AssertTrue('and the parent''s again', FTree.ParentShowHint);
  FTree.XMouseMove([], 130, MidY(FTree.GetFirst));
  FTree.XMouseLeave;
  AssertFalse('off when the pointer leaves', LclShowHint);
  { with ShowHint on nothing is lent, and nothing taken back }
  FTree.ShowHint := True;
  FTree.XMouseMove([], 130, MidY(FTree.GetFirst));
  AskHint(130, MidY(FTree.GetFirst), t, r);
  AssertEquals('the event''s hint wins', 'from the event', t);
  FTree.XMouseMove([], 30, MidY(FTree.GetFirst));
  FTree.XMouseLeave;
  AssertTrue('it stays on', LclShowHint);
end;

{ LCL works out how long a hint stays from the control's own Hint, before it asks for the text.
  Breaks when a cell's or a node's text, which is longer or shorter, stays that long. }
procedure TTreeCutTextTest.TestTheHintStaysAsLongAsItsTextTakes;
var
  t: string;
  r: TRect;

  function Pause(const S: string): Integer;
  begin
    Result := Application.HintHidePause + Application.HintHidePausePerChar * Length(S);
  end;

begin
  AssertTrue('precondition: a longer text stays longer', Pause(WIDE) > Pause(''));
  FTree.Options := FTree.Options + [toCutTextHints];
  Columns([60, 200]);
  FTree.Items.AddChild(nil, WIDE);
  FTree.Items.AddChild(nil, 'x').Hint := 'about it';
  AskHint(10, MidY(N(0)), t, r);
  AssertEquals('precondition', WIDE, t);
  AssertEquals('the text of a cut cell', Pause(WIDE), FHideAfter);
  AskHint(10, MidY(N(1)), t, r);
  AssertEquals('precondition', 'about it', t);
  AssertEquals('a node''s own hint', Pause('about it'), FHideAfter);
  FTree.Hint := 'the tree''s own hint';
  AskHint(70, MidY(N(0)), t, r);
  AssertEquals('precondition', FTree.Hint, t);
  AssertEquals('the tree''s, as LCL has it', Pause(FTree.Hint), FHideAfter);
end;

{ On a cut cell LCL has to see ShowHint on. Breaks when the application sees that too, or a
  form file written at that moment holds it. }
procedure TTreeCutTextTest.TestShowHintReadsAsTheApplicationSetIt;
var
  before: string;
begin
  CutTree;
  before := Written;
  Hover(1);
  AssertTrue('precondition: LCL has it on', LclShowHint);
  AssertFalse('ShowHint is off', FTree.ShowHint);
  AssertTrue('and the parent''s', FTree.ParentShowHint);
  AssertEquals('stored as before', before, Written);
  FTree.XMouseLeave;
  FTree.ParentShowHint := False;
  before := Written;
  AssertTrue('precondition: that is stored', Pos('ParentShowHint = False', before) > 0);
  Hover(1);
  AssertTrue('precondition: LCL has it on', LclShowHint);
  AssertFalse('not the parent''s any more', FTree.ParentShowHint);
  AssertEquals('stored as that', before, Written);
end;

{ Breaks when what the application sets while the pointer is on a cut cell is undone as the
  pointer leaves it. }
procedure TTreeCutTextTest.TestWhatTheApplicationSetsMeanwhileStays;
var
  t: string;
  r: TRect;
begin
  FTree.Hint := 'the tree';
  CutTree;
  Hover(1);
  FTree.ShowHint := True;
  AssertTrue('on', FTree.ShowHint);
  AssertFalse('by itself', FTree.ParentShowHint);
  AskHint(30, MidY(FTree.GetFirst), t, r);
  AssertEquals('the tree''s own hint shows now', 'the tree', t);
  FTree.XMouseLeave;
  AssertTrue('still on', FTree.ShowHint);
  AssertTrue('for LCL too', LclShowHint);

  FTree.ShowHint := False;
  AssertFalse('precondition: set, so not the parent''s', FTree.ParentShowHint);
  Hover(1);
  FTree.ParentShowHint := True;
  AssertTrue('the parent''s', FTree.ParentShowHint);
  FTree.XMouseLeave;
  AssertTrue('still the parent''s', FTree.ParentShowHint);

  { set to what it is: nothing is lost, and the cell shows its text at the next move }
  Hover(1);
  FTree.ShowHint := False;
  AssertTrue('LCL''s rule: the same value leaves ParentShowHint', FTree.ParentShowHint);
  Hover(1);
  AssertTrue('the cell''s text goes on showing', LclShowHint);
end;

procedure TTreeCutTextTest.TestTheParentsShowHintIsFollowedMeanwhile;
var
  f: TForm;
begin
  f := TForm.CreateNew(nil);
  try
    FTree.Parent := f;
    CutTree;
    Hover(1);
    AssertTrue('precondition: LCL has it on', LclShowHint);
    f.ShowHint := True;
    AssertTrue('the parent''s value', FTree.ShowHint);
    AssertEquals('which a form file does not hold', 0, Pos('ShowHint = ', Written));
    FTree.XMouseLeave;
    AssertTrue('and after', LclShowHint);
    AssertEquals('nor then', 0, Pos('ShowHint = ', Written));
    Hover(1);
    f.ShowHint := False;
    AssertFalse('and back', FTree.ShowHint);
    AssertFalse('nothing was borrowed', LclShowHint);
    { not the parent's: its value is nothing to this tree }
    FTree.ParentShowHint := False;
    Hover(0);
    Hover(1);
    AssertTrue('precondition: LCL has it on', LclShowHint);
    f.ShowHint := True;
    AssertFalse('its own stays off', FTree.ShowHint);
  finally
    FTree.Parent := nil;
    f.Free;
  end;
end;

{ Breaks when the tree's own hint, which is off, shows between the option being taken off and
  the next move of the pointer. }
procedure TTreeCutTextTest.TestTheOptionTakenOffWhileACutCellShows;
var
  t: string;
  r: TRect;
begin
  FTree.Hint := 'the tree';
  CutTree;
  Hover(1);
  AssertTrue('precondition: LCL has it on', LclShowHint);
  FTree.Options := FTree.Options - [toCutTextHints];
  AskHint(130, MidY(FTree.GetFirst), t, r);
  AssertEquals('nothing', '', t);
  Hover(1);
  AssertFalse('and off at the next move', LclShowHint);
end;

{ Breaks when every move of the pointer inside a cell asks for its text and font again. }
procedure TTreeCutTextTest.TestACellIsMeasuredOnceWhileThePointerIsOnIt;
var
  i, texts, fonts, x, y: Integer;
begin
  CutTree;
  FTree.OnPaintText := @CountedFont;
  y := MidY(FTree.GetFirst);
  FTree.XMouseMove([], 105, y);
  AssertTrue('precondition: a cut cell', LclShowHint);
  texts := FTexts;
  fonts := FFonts;
  AssertTrue('precondition: it was measured', (texts > 0) and (fonts > 0));
  for i := 1 to 50 do FTree.XMouseMove([], 105 + i, y + i mod 5);
  AssertEquals('no text asked for again', texts, FTexts);
  AssertEquals('nor a font', fonts, FFonts);
  AssertTrue('its text goes on showing', LclShowHint);
  { a cell that fits is remembered just so }
  FTree.XMouseMove([], 30, y);
  texts := FTexts;
  AssertFalse('precondition: it fits', LclShowHint);
  for i := 1 to 50 do FTree.XMouseMove([], 30 + i, y);
  AssertEquals('no text asked for again there', texts, FTexts);
  { the next column and the next row are other cells }
  for x := 1 to 2 do
  begin
    texts := FTexts;
    if x = 1 then FTree.XMouseMove([], 130, y) else FTree.XMouseMove([], 130, y + 20);
    AssertTrue('another cell is measured', FTexts > texts);
  end;
  { and the same one after the pointer was away }
  FTree.XMouseLeave;
  AssertFalse('precondition: given back', LclShowHint);
  FTree.XMouseMove([], 130, y + 20);
  AssertTrue('its text shows again', LclShowHint);
end;

{ Breaks when the answer outlives what it was worked out from. }
procedure TTreeCutTextTest.TestWhatChangesTheCellHasItMeasuredAgain;
var
  i: Integer;
begin
  CutTree;
  Hover(1);
  AssertTrue('precondition: cut', LclShowHint);
  FWide := 'x';
  FTree.Invalidate;   { how a virtual tree's application says its texts are others }
  CheckMeasuredAgain('the text');
  AssertFalse('it fits now', LclShowHint);
  FWide := WIDE;
  FTree.BeginUpdate;
  FTree.NodeHeight[FTree.GetFirst] := 24;
  CheckMeasuredAgain('a change in a batch');
  AssertTrue('cut', LclShowHint);
  FTree.EndUpdate;
  Hover(1);
  FTree.Header.Columns[1].Width := 300;
  CheckMeasuredAgain('the column');
  AssertFalse('wide enough', LclShowHint);
  FTree.Header.Columns[1].Width := 60;
  Hover(1);
  FCtl.LoadThemeCss(THEME_CSS + ' TyTreeNode { font-size: 6px; }');
  CheckMeasuredAgain('the theme');
  FTree.Font.Size := FTree.Font.Size + 3;
  CheckMeasuredAgain('the font');
  FTree.Options := FTree.Options + [toFullRowSelect];
  CheckMeasuredAgain('the options');
  FTree.HideSelection := False;
  Hover(1);
  FTree.FocusedNode := FTree.GetFirst;
  CheckMeasuredAgain('the selection');

  { the row under the pointer can look different, and lights only after the move }
  FTree.HotTrack := True;
  FTree.XMouseLeave;
  Hover(1);
  CheckMeasuredAgain('the row lights');

  { without columns, the view }
  FTree.OnGetTextWithType := nil;
  FTree.RootNodeCount := 0;
  FTree.HotTrack := False;
  FTree.Header.Columns.Clear;
  FTree.Items.AddChild(nil, WIDE);
  FTree.XMouseMove([], 20, MidY(N(0)));
  AssertFalse('all of it is in view', LclShowHint);
  i := FTree.Width;
  FTree.Width := 40;
  AssertTrue('precondition: too narrow', FTree.IsTextCut(N(0), -1));
  FTree.XMouseMove([], 20, MidY(N(0)));
  AssertTrue('and not in a narrower one', LclShowHint);
  FTree.Width := i;
  FTree.XMouseMove([], 20, MidY(N(0)));
  AssertFalse('and again', LclShowHint);
  FTree.Items[0].Text := StringOfChar('m', 400);
  AssertTrue('precondition: too long', FTree.IsTextCut(N(0), -1));
  FTree.XMouseMove([], 20, MidY(N(0)));
  AssertTrue('an item''s text', LclShowHint);
  FTree.BeginUpdate;
  FTree.Items[0].Text := 'x';
  FTree.XMouseMove([], 20, MidY(N(0)));
  AssertFalse('in a batch', LclShowHint);
  FTree.EndUpdate;
end;

{ Off in a new tree, by a name a form file can hold. }
procedure TTreeCutTextTest.TestTheOptionIsStored;
var
  bin: TMemoryStream;
  txt: TStringStream;
begin
  AssertFalse('off', toCutTextHints in FTree.Options);
  txt := TStringStream.Create('object T: TTyTreeView' + LineEnding
    + '  Options = [toCutTextHints]' + LineEnding + 'end');
  bin := TMemoryStream.Create;
  try
    ObjectTextToBinary(txt, bin);
    bin.Position := 0;
    bin.ReadComponent(FTree);
    AssertTrue('read', FTree.Options = [toCutTextHints]);
  finally
    bin.Free;
    txt.Free;
  end;
end;

{ ── #747 right to left, scrolled ──────────────────────────────────────────── }

const
  LONG_LATIN = 'Start of a caption much longer than the tree is wide, then its middle and at last its end';
  { kovets arokh meod: "a file, a very long one" }
  HEBREW = #$D7#$A7#$D7#$95#$D7#$91#$D7#$A5' '#$D7#$90#$D7#$A8#$D7#$95#$D7#$9A' '#$D7#$9E#$D7#$90#$D7#$95#$D7#$93' ';
  LONG_HEBREW = HEBREW + HEBREW + HEBREW + HEBREW + HEBREW;

procedure TTreeMirroredScrollTest.SetUp;
var
  alpha, it: TTyTreeNodeItem;
begin
  inherited SetUp;
  FTree.ShowRoot := True;
  FTree.ShowTreeLines := True;
  FTree.StyleOverride := '--treeview-lines: classic; --treeview-lines-style: dotted; '
    + '--treeview-lines-color: #ff00ff; --treeview-expander: plus-minus';
  FTree.HideSelection := False;
  FTree.Options := FTree.Options + [toCheckSupport];
  FTree.Images := FRed;
  FTree.StateImages := FStates;
  { rows: 0 Alpha, 1 Mid (a child, closed), 2 the long one, 3 the Hebrew one, 4 Beta }
  alpha := FTree.Items.AddChild(nil, 'Alpha');
  it := FTree.Items.AddChild(alpha, 'Mid');
  it.CheckType := ctCheckBox;
  it.StateIndex := 0;
  FTree.Items.AddChild(it, 'Below');
  it := FTree.Items.AddChild(alpha, LONG_LATIN);
  it.ImageIndex := 0;
  it.CheckType := ctCheckBox;
  it := FTree.Items.AddChild(alpha, LONG_HEBREW);
  it.StateIndex := 0;
  FTree.Items.AddChild(nil, 'Beta').ImageIndex := 0;
  alpha.Expanded := True;
  FTree.BiDiMode := bdRightToLeft;
  FTree.NodeSelected[ItemNode(LONG_LATIN)] := True;
end;

procedure TTreeMirroredScrollTest.DrawRow(Sender: TTyCustomTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect);
begin
  Sender.DefaultDrawCell(ACanvas, Node, Column, ACellRect);
end;

procedure TTreeMirroredScrollTest.NotTheTrees(Sender: TTyCustomTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState;
  var DefaultDraw: Boolean);
begin
  DefaultDraw := False;
end;

function TTreeMirroredScrollTest.Shot: TBGRABitmap;
begin
  Result := FTree.XRenderAt(FTree.Font.PixelsPerInch);
end;

procedure TTreeMirroredScrollTest.CheckTheViewIsAWindow(const AWhat: string);
const
  WIDER = 1600;   { a whole number of dash periods, whatever the density }
var
  wide, pic: TBGRABitmap;
  wideCR, CR: TRect;
  w, h, i, s, last, dx, x, y, bad, badX, badY: Integer;
  wideParts: array of array of TTyTreeHitPart;
  wideHits: array of array of THitTests;
  ys: array of Integer;
  part: TTyTreeHitPart;
  what: string;
  node: PTyTreeNode;
begin
  w := FTree.Width;
  h := FTree.Height;
  FTree.ScrolledLeft := 0;
  FTree.SetBounds(0, 0, w + WIDER, h);
  Shot.Free;
  wide := Shot;
  try
    wideCR := FTree.ContentRect;
    AssertTrue(AWhat + ': precondition: all of it fits there', FTree.RangeX <= wideCR.Width);
    SetLength(ys, 5);
    SetLength(wideParts, 5);
    SetLength(wideHits, 5);
    node := FTree.GetFirst;
    for i := 0 to 4 do
    begin
      ys[i] := MidY(node);
      node := FTree.GetNextVisibleNoInit(node);
      SetLength(wideParts[i], FTree.Width);
      SetLength(wideHits[i], FTree.Width);
      for x := 0 to FTree.Width - 1 do
      begin
        FTree.GetNodeAtPoint(x, ys[i], wideParts[i][x]);
        wideHits[i][x] := FTree.GetHitTestInfoAt(x, ys[i]);
      end;
    end;
    FTree.SetBounds(0, 0, w, h);
    Shot.Free;
    AssertTrue(AWhat + ': precondition: a bar', FTree.HScroll.Visible);
    last := FTree.HScroll.Max;
    AssertTrue(AWhat + ': precondition: enough to scroll', last > 60);
    for i := 0 to 5 do
    begin
      case i of
        0: s := 1;
        1: s := 12;
        2: s := 37;
        3: s := last div 2;
        4: s := last - 5;
      else
        s := last;
      end;
      what := Format('%s, scrolled by %d', [AWhat, s]);
      FTree.HScroll.Position := s;
      AssertEquals(what + ': precondition', s, FTree.ScrolledLeft);
      CR := FTree.ContentRect;
      dx := wideCR.Right - CR.Right - s;
      pic := Shot;
      try
        if i = 1 then
        begin
          AssertTrue(what + ': an image', CountColour(pic, CR, 255, 0, 0) > 40);
          AssertTrue(what + ': a state image', CountColour(pic, CR, 0, 0, 255) > 40);
          AssertTrue(what + ': a line', CountColour(pic, CR, 255, 0, 255) > 4);
        end;
        bad := 0;
        badX := -1;
        badY := -1;
        for y := CR.Top to CR.Bottom - 1 do
          for x := CR.Left to CR.Right - 1 do
            if pic.GetPixel(x, y) <> wide.GetPixel(x + dx, y) then
            begin
              if bad = 0 then
              begin
                badX := x;
                badY := y;
              end;
              Inc(bad);
            end;
        AssertEquals(Format('%s: pixels that are not the content''s there, the first at %d,%d',
          [what, badX, badY]), 0, bad);
        { what has gone out at the right is not seen in the padding or under a vertical bar }
        bad := 0;
        for y := CR.Top to CR.Bottom - 1 do
          for x := 0 to FTree.Width - 1 do
            if ((x < CR.Left) or (x >= CR.Right)) and (pic.GetPixel(x, y) <> BGRAWhite) then Inc(bad);
        AssertEquals(what + ': pixels beside the content rect', 0, bad);
      finally
        pic.Free;
      end;
      for y := 0 to 4 do
        for x := CR.Left to CR.Right - 1 do
        begin
          FTree.GetNodeAtPoint(x, ys[y], part);
          if (part <> wideParts[y][x + dx])
            or (FTree.GetHitTestInfoAt(x, ys[y]) <> wideHits[y][x + dx]) then
            Fail(Format('%s: row %d, x=%d: another part is hit (%d) than is painted (%d)',
              [what, y, x, Ord(part), Ord(wideParts[y][x + dx])]));
        end;
    end;
  finally
    wide.Free;
  end;
end;

{ Breaks when any one thing in a row stays where it is, goes the other way or by another
  distance, when a caption's end cannot be scrolled to, or when a click looks for a thing
  where it was. }
procedure TTreeMirroredScrollTest.TestTheViewIsAWindowOnTheContent;
var
  i: Integer;
begin
  CheckTheViewIsAWindow('boxes');
  FTree.StyleOverride := '--treeview-lines-color: #ff00ff';
  CheckTheViewIsAWindow('chevrons and guides');
  FTree.Options := FTree.Options + [toFullRowSelect];
  CheckTheViewIsAWindow('the whole row selected');
  FTree.Options := FTree.Options - [toFullRowSelect];
  for i := 1 to 30 do FTree.Items.AddChild(nil, 'More');
  CheckTheViewIsAWindow('a vertical bar too');
  FCtl.LoadThemeCss(THEME_CSS + ' TyTreeView { padding: 3px; }');
  FTree.StyleOverride := '--treeview-lines: classic; --treeview-lines-style: dotted; '
    + '--treeview-lines-color: #ff00ff; --treeview-expander: plus-minus';
  FTree.Font.PixelsPerInch := 144;
  FTree.SetBounds(0, 0, 400, 300);
  CheckTheViewIsAWindow('150%, with a padding');
end;

{ An owner-draw handler that leaves the content to DefaultDrawCell. }
procedure TTreeMirroredScrollTest.TestWithDefaultDrawCellToo;
var
  own, cells: TBGRABitmap;
begin
  FTree.OnBeforeCellPaint := @NotTheTrees;
  FTree.OnAfterCellPaint := @DrawRow;
  CheckTheViewIsAWindow('DefaultDrawCell');
  { in columns the text has its cell, scrolled or not: the long one is cut as the tree cuts it }
  (FTree.Header.Columns.Add as TTyColumn).Width := 200;
  (FTree.Header.Columns.Add as TTyColumn).Width := 300;
  FTree.ClearSelection;
  FTree.ScrolledLeft := 40;
  AssertEquals('precondition: scrolled', 40, FTree.ScrolledLeft);
  cells := Shot;
  FTree.OnBeforeCellPaint := nil;
  FTree.OnAfterCellPaint := nil;
  own := nil;
  try
    own := Shot;
    AssertTrue('columns: the same as without the handler',
      SameRow(own, cells, FTree.Items[3].Node));
  finally
    own.Free;
    cells.Free;
  end;
end;

function TTreeMirroredScrollTest.SameRow(A, B: TBGRABitmap; ANode: PTyTreeNode): Boolean;
var
  r: TRect;
  x, y: Integer;
begin
  AssertTrue('precondition: on screen', FTree.GetCellRect(ANode, -1, r));
  for y := r.Top to r.Bottom - 1 do
    for x := r.Left to r.Right - 1 do
      if A.GetPixel(x, y) <> B.GetPixel(x, y) then Exit(False);
  Result := True;
end;

{ A view that is not scrolled shows the start of a caption that does not fit, and '...'.
  Breaks when that is no longer so; and when, scrolled, it is still the start that shows. }
procedure TTreeMirroredScrollTest.TestAtRestALongCaptionIsDrawnAsItWas;
var
  i: Integer;
  a, b: TBGRABitmap;
  it: TTyTreeNodeItem;
begin
  Shot.Free;
  it := FTree.Items[3];
  AssertEquals('precondition', LONG_LATIN, it.Text);
  for i := 0 to 1 do
  begin
    if i = 1 then FTree.HScroll.Position := 1;
    it.Text := LONG_LATIN;
    b := nil;
    a := Shot;
    try
      it.Text := Copy(LONG_LATIN, 1, Length(LONG_LATIN) - 3) + 'END';
      b := Shot;
      AssertEquals('precondition: still there', i, FTree.ScrolledLeft);
      if i = 0 then
        AssertTrue('at rest the end of the caption is not what shows', SameRow(a, b, it.Node))
      else
        AssertFalse('scrolled, the end is next to the image', SameRow(a, b, it.Node));
    finally
      b.Free;
      a.Free;
    end;
  end;
end;

procedure TTreeMirroredScrollTest.TestTheBarStartsAtTheRight;
begin
  Shot.Free;
  AssertTrue('its low end is at the right', FTree.HScroll.MirrorHorizontal);
  AssertEquals('where the reading starts', 0, FTree.HScroll.Position);
  FTree.HScroll.Position := FTree.HScroll.Max;
  AssertEquals('the far end of the widest row, 4 px after its text',
    FTree.RangeX - FTree.ContentRect.Width, FTree.ScrolledLeft);
end;

procedure TTreeMirroredScrollTest.TestTheExpanderIsClickedWhereItHasGone;
var
  mid: PTyTreeNode;
  r0, r: TRect;
  y: Integer;
begin
  mid := ItemNode('Mid');
  Shot.Free;
  AssertTrue(FTree.DisplayExpandSignRect(mid, r0));
  FTree.HScroll.Position := 14;
  AssertTrue(FTree.DisplayExpandSignRect(mid, r));
  AssertEquals('it has moved right', r0.Left + 14, r.Left);
  AssertEquals(r0.Right + 14, r.Right);
  y := (r.Top + r.Bottom) div 2;
  FTree.XMouseDown(mbLeft, [ssLeft], r0.Left, y);
  FTree.XMouseUp(mbLeft, [], r0.Left, y);
  AssertFalse('a click where it was does not open the node', FTree.Expanded[mid]);
  FTree.XMouseDown(mbLeft, [ssLeft], (r.Left + r.Right) div 2, y);
  FTree.XMouseUp(mbLeft, [], (r.Left + r.Right) div 2, y);
  AssertTrue('one where it is does', FTree.Expanded[mid]);
end;

{ DisplayRect(TextOnly) and IsTextCut: what a handler places its own things by. }
procedure TTreeMirroredScrollTest.TestTheRectsMoveWithIt;
var
  mid: PTyTreeNode;
  r0, r, row: TRect;
begin
  mid := ItemNode('Mid');
  Shot.Free;
  AssertTrue(FTree.DisplayRect(mid, True, r0));
  AssertFalse('precondition: all of it shows', FTree.IsTextCut(mid, -1));
  FTree.HScroll.Position := 30;
  AssertTrue(FTree.DisplayRect(mid, True, r));
  AssertEquals('the caption''s edge at the reading start', r0.Right + 30, r.Right);
  AssertEquals('the other one is the view''s', r0.Left, r.Left);
  AssertFalse('it is still in view', FTree.IsTextCut(mid, -1));
  { the text begins at the caption's edge, 2 px right of that rect }
  FTree.HScroll.Position := FTree.ContentRect.Right - (r0.Right + 2);
  AssertFalse('it touches the view''s edge', FTree.IsTextCut(mid, -1));
  FTree.HScroll.Position := FTree.ContentRect.Right - (r0.Right + 2) + 1;
  AssertTrue('and is one pixel past it', FTree.IsTextCut(mid, -1));
  AssertTrue(FTree.DisplayRect(mid, False, row));
  AssertEquals('the row itself is the view''s', FTree.ContentRect.Right, row.Right);
end;

procedure TTreeMirroredScrollTest.TestTheEditorMovesWithItAndStaysInTheView;
var
  mid: PTyTreeNode;
  right: Integer;
begin
  FTree.Options := FTree.Options + [toEditable];
  Shot.Free;
  mid := ItemNode('Mid');
  AssertTrue('precondition: it opens', FTree.EditNode(mid, -1));
  right := FTree.Editor.BoundsRect.Right;
  AssertTrue('precondition: next to the check box', right < FTree.ContentRect.Right - 32);
  FTree.HScroll.Position := 20;
  AssertTrue('still open', FTree.Editor.Visible);
  AssertEquals('it goes with the caption', right + 20, FTree.Editor.BoundsRect.Right);
  FTree.HScroll.Position := FTree.HScroll.Max;
  AssertEquals('but not out of the view', FTree.ContentRect.Right, FTree.Editor.BoundsRect.Right);
  FTree.HScroll.Position := 0;
  AssertEquals('and back', right, FTree.Editor.BoundsRect.Right);
  FTree.CancelEdit;
  FTree.HScroll.Position := 20;
  AssertTrue('opened in a scrolled view', FTree.EditNode(mid, -1));
  AssertEquals('it opens there', right + 20, FTree.Editor.BoundsRect.Right);
end;

{ The mark of a drop runs from the caption's reading start to the far edge of the view, as
  from left to right: here from its right edge to the left. }
procedure TTreeMirroredScrollTest.TestTheDropMarkStartsAtTheCaption;
var
  mid: PTyTreeNode;
  i, x, first, last: Integer;
  cell, r: TRect;
  bmp: TBGRABitmap;
  p: TBGRAPixel;
  mode: TTyTreeDropMode;
begin
  FTree.StyleOverride := '--treeview-lines: none';
  for i := 1 to 30 do FTree.Items.AddChild(nil, 'More');   { a vertical bar at the right }
  mid := ItemNode('Mid');
  Shot.Free;
  for i := 0 to 4 do
  begin
    if i = 2 then
    begin
      (FTree.Header.Columns.Add as TTyColumn).Width := 200;
      (FTree.Header.Columns.Add as TTyColumn).Width := 300;
      Shot.Free;
    end;
    { without columns, then with: at rest, and scrolled -- as far as the caption still
      begins in view, or until it does not; and from left to right }
    if i = 4 then FTree.BiDiMode := bdLeftToRight;
    case i of
      0, 2, 4: FTree.HScroll.Position := 0;
      1: FTree.HScroll.Position := 25;
      3: FTree.HScroll.Position := 110;
    end;
    if i = 1 then mode := dmAbove else mode := dmBelow;
    FTree.XDragState(FTree.GetFirst, mid, mode);
    AssertTrue(FTree.GetCellRect(mid, -1, cell));
    if mode = dmAbove then cell.Bottom := cell.Top + 1;
    AssertTrue(FTree.DisplayRect(mid, True, r));
    bmp := Shot;
    try
      first := -1;
      last := -1;
      for x := 0 to bmp.Width - 1 do
      begin
        p := bmp.GetPixel(x, cell.Bottom - 1);
        if (Abs(p.red - $3B) < 8) and (Abs(p.green - $82) < 8) and (Abs(p.blue - $F6) < 8) then
        begin
          if first < 0 then first := x;
          last := x;
        end;
      end;
    finally
      bmp.Free;
    end;
    if i = 3 then
      AssertTrue('precondition: it begins out of view', r.Right > FTree.ContentRect.Right);
    if i = 4 then
    begin
      AssertEquals('left to right: from the caption''s left edge', r.Left, first);
      AssertEquals('to the right edge of the view', FTree.ContentRect.Right - 1, last);
      Continue;
    end;
    AssertEquals(Format('%d: from the left edge of the view', [i]), FTree.ContentRect.Left, first);
    AssertEquals(Format('%d: to the caption''s right edge, and not past the view''s', [i]),
      Min(r.Right, FTree.ContentRect.Right) - 1, last);
  end;
end;

{ What left to right had before: the content goes left by the offset. }
procedure TTreeMirroredScrollTest.TestLeftToRightIsAsItWas;
var
  a, b: TBGRABitmap;
  x, y, bad: Integer;
  CR: TRect;
begin
  FTree.BiDiMode := bdLeftToRight;
  Shot.Free;
  AssertFalse('the bar starts at the left', FTree.HScroll.MirrorHorizontal);
  CR := FTree.ContentRect;
  FTree.Items.DeleteItem(FTree.Items[4]);   { from left to right a Hebrew caption is cut otherwise }
  FTree.Items[3].Text := LONG_LATIN + LONG_LATIN;
  { dashes of a period of 8 px: moved the wrong way they would show it }
  FTree.StyleOverride := '--treeview-lines: classic; --treeview-lines-style: 5px 3px; '
    + '--treeview-lines-color: #ff00ff; --treeview-expander: plus-minus';
  FTree.HScroll.Position := 0;
  Shot.Free;
  b := nil;
  a := Shot;
  try
    FTree.HScroll.Position := 10;
    b := Shot;
    AssertTrue('precondition: lines', CountColour(b, CR, 255, 0, 255) > 20);
    bad := 0;
    { the last 40 px hold the '...', which is at the view's edge }
    for y := CR.Top to CR.Bottom - 1 do
      for x := CR.Left to CR.Right - 1 - 10 - 40 do
        if a.GetPixel(x + 10, y) <> b.GetPixel(x, y) then Inc(bad);
    AssertEquals('pixels that have not gone 10 to the left', 0, bad);
  finally
    b.Free;
    a.Free;
  end;
  { what has gone out at the left is seen up to the frame, in a wide padding too }
  FCtl.LoadThemeCss(THEME_CSS + ' TyTreeView { padding: 3px 20px; }');
  FTree.HScroll.Position := 150;
  b := Shot;
  try
    AssertTrue('the caption goes on into the padding',
      CountColour(b, Rect(0, 0, FTree.ContentRect.Left, FTree.Height), $3B, $82, $F6) > 40);
  finally
    b.Free;
  end;
end;

{ ── #748 the horizontal range ─────────────────────────────────────────────── }

const
  WIDE_TEXT = 'a caption that is by far the widest in this tree, and wider than the view is, by half at least';
  HALF_TEXT = 'a caption that is by far the widest in this tree, and wider than the view is, by ha';

procedure TTreeRangeTest.SetUp;
begin
  inherited SetUp;
  FTexts := TStringList.Create;
  FTenW := FTree.XTextWidth(StringOfChar('w', 10));
end;

procedure TTreeRangeTest.TearDown;
begin
  inherited TearDown;
  FreeAndNil(FTexts);
end;

procedure TTreeRangeTest.TextOf(Sender: TTyCustomTreeView; Node: PTyTreeNode; var Text: string);
begin
  Text := FTexts[Node^.Index];
end;

procedure TTreeRangeTest.HigherRow(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
  var ANodeHeight: Integer);
begin
  ANodeHeight := 26;
end;

procedure TTreeRangeTest.InitOpen(Sender: TTyCustomTreeView; ParentNode, Node: PTyTreeNode;
  var InitStates: TTyNodeInitStates);
begin
  if Sender.GetNodeLevel(Node) = 0 then InitStates := InitStates + [ivsHasChildren, ivsExpanded];
end;

procedure TTreeRangeTest.OneChild(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  var ChildCount: Cardinal);
begin
  ChildCount := 1;
end;

{ Row 1 has a text that fits the room there is -- which is less when the bars it brings are
  there. }
procedure TTreeRangeTest.RoomText(Sender: TTyCustomTreeView; Node: PTyTreeNode; var Text: string);
var
  r: TRect;
begin
  Text := 'row ' + IntToStr(Node^.Index);
  if Node^.Index <> 1 then Exit;
  if FByRoom = 0 then
  begin
    if Sender.ContentRect.Width >= FTree.Width - 5 then Text := WIDE_TEXT else Text := 'short';
    Exit;
  end;
  if not Sender.DisplayRect(Node, True, r) then Exit;
  Text := StringOfChar('w', Max(1, (r.Right - r.Left) * 10 div FTenW));
end;

procedure TTreeRangeTest.SetTextByRoom(Sender: TTyCustomTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState;
  var DefaultDraw: Boolean);
begin
  if Sender.ContentRect.Width >= FTree.Width - 5 then Sender.Items[1].Text := WIDE_TEXT
  else Sender.Items[1].Text := 'short';
end;

procedure TTreeRangeTest.EmptyIt(Sender: TTyCustomTreeView; ACanvas: TCanvas; Node: PTyTreeNode;
  Column: Integer; const ACellRect: TRect; AState: TOwnerDrawState; var DefaultDraw: Boolean);
begin
  Sender.Items[0].Text := '';
end;

procedure TTreeRangeTest.SetTextByRoomAfter(Sender: TTyCustomTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect);
var
  dummy: Boolean;
begin
  dummy := True;
  SetTextByRoom(Sender, ACanvas, Node, Column, ACellRect, [], dummy);
end;

procedure TTreeRangeTest.EmptyItAfter(Sender: TTyCustomTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect);
begin
  Sender.Items[0].Text := '';
end;

procedure TTreeRangeTest.NothingAfter(Sender: TTyCustomTreeView; ACanvas: TCanvas;
  Node: PTyTreeNode; Column: Integer; const ACellRect: TRect);
begin
end;

procedure TTreeRangeTest.LoadingText(Sender: TTyCustomTreeView; Node: PTyTreeNode;
  var Text: string);
begin
  if FTexts.Objects[Node^.Index] <> nil then
    Text := FTexts[Node^.Index]
  else
  begin
    Text := WIDE_TEXT;
    FTexts.Objects[Node^.Index] := Self;   { read }
    Sender.Invalidate;
  end;
end;

function TTreeRangeTest.PointerPaints(Y: Integer): Integer;
var
  bar: Boolean;
begin
  Result := 0;
  repeat
    bar := FTree.HScroll.Visible;
    if bar then FTree.XMouseLeave else FTree.XMouseMove([], 40, Y);
    Inc(Result, PaintsToSettle);
  until (FTree.HScroll.Visible = bar) or (Result >= 40);
end;

function TTreeRangeTest.PaintsToSettle: Integer;
var
  asked: Integer;
begin
  Result := 0;
  repeat
    asked := FTree.Invalidations;
    Paint;
    Inc(Result);
  until (FTree.Invalidations = asked) or (Result = 20);
end;

function TTreeRangeTest.Bars: string;
begin
  Result := '--';
  if FTree.HScroll.Visible then Result[1] := 'H';
  if FTree.VScroll.Visible then Result[2] := 'V';
end;

procedure TTreeRangeTest.Paint;
begin
  FTree.XRender.Free;
end;

function TTreeRangeTest.Fresh: Integer;
var
  t: Integer;
begin
  t := FTree.ScrolledTop;
  FTree.ShowRoot := not FTree.ShowRoot;
  FTree.ShowRoot := not FTree.ShowRoot;   { InvalidateTreeLayout: nothing is known any more }
  AssertEquals('precondition: nothing measured', 0, FTree.RangeX);
  AssertEquals('precondition: the same rows in view', t, FTree.ScrolledTop);
  Paint;
  Result := FTree.RangeX;
end;

procedure TTreeRangeTest.Fill(AShort: Integer);
var
  i: Integer;
begin
  FTree.BeginUpdate;
  try
    for i := 1 to AShort do FTree.Items.AddChild(nil, 'item ' + IntToStr(i mod 10));
    FTree.Items.AddChild(nil, WIDE_TEXT);
  finally
    FTree.EndUpdate;
  end;
  Paint;
end;

procedure TTreeRangeTest.FillVirtual(ACount: Integer);
var
  i: Integer;
begin
  for i := 0 to ACount - 1 do FTexts.Add('row ' + IntToStr(i mod 10));
  FTree.OnGetText := @TextOf;
  FTree.RootNodeCount := ACount;
end;

procedure TTreeRangeTest.TestAShorterCaptionNarrowsIt;
var
  wide, got: Integer;
begin
  Fill(4);
  wide := FTree.RangeX;
  AssertTrue('precondition: a bar', (wide > FTree.Width) and FTree.HScroll.Visible);
  FTree.Items[4].Text := HALF_TEXT;
  Paint;
  got := FTree.RangeX;
  AssertTrue(Format('narrower at once: %d, was %d', [got, wide]), got < wide);
  AssertEquals('and as wide as it is', Fresh, got);
  FTree.Items[4].Text := 'x';
  Paint;
  got := FTree.RangeX;
  AssertFalse('no bar for what fits', FTree.HScroll.Visible);
  AssertEquals('another row is the widest now', Fresh, got);
end;

procedure TTreeRangeTest.TestTheOffsetStaysWhereItFits;
var
  asked, wide: Integer;
begin
  Fill(4);
  wide := FTree.RangeX;
  FTree.Items[0].Text := HALF_TEXT;
  Paint;
  FTree.HScroll.Position := 5;
  Paint;
  FTree.Items[4].Text := 'x';
  AssertEquals('nothing moves before the paint', 5, FTree.ScrolledLeft);
  asked := FTree.Invalidations;
  Paint;
  AssertTrue('the range is narrower', FTree.RangeX < wide);
  AssertEquals('there is that much to scroll still', 5, FTree.ScrolledLeft);
  AssertEquals('so the picture is right, and no other is asked for', asked, FTree.Invalidations);
  AssertEquals('the bar knows', FTree.RangeX - FTree.ContentRect.Width, FTree.HScroll.Max);
end;

{ The paint that finds the range narrower has painted at the old offset: it has to ask for
  another. }
procedure TTreeRangeTest.TestTheOffsetIsHeldToTheNewRange;
var
  asked: Integer;
begin
  Fill(4);
  FTree.HScroll.Position := FTree.HScroll.Max;
  Paint;
  FTree.Items[0].Text := HALF_TEXT;
  Paint;
  FTree.Items[4].Text := 'x';
  asked := FTree.Invalidations;
  Paint;
  AssertEquals('as far as there is content', FTree.RangeX - FTree.ContentRect.Width,
    FTree.ScrolledLeft);
  AssertTrue('and it is painted there', FTree.Invalidations > asked);
  asked := FTree.Invalidations;
  Paint;
  AssertEquals('once', asked, FTree.Invalidations);
end;

{ The bar that goes leaves the rows more room, and a tree at the bottom shows more of what is
  above: the paint that finds the range narrower has painted the rows too high. }
procedure TTreeRangeTest.TestWithoutTheBarTheRowsGoDown;
var
  mirrored: Boolean;
  asked, was: Integer;
  r: TRect;
begin
  FTree.Options := FTree.Options + [toEditable];
  for mirrored := False to True do
  begin
    if mirrored then FTree.BiDiMode := bdRightToLeft;
    FTree.Items.Clear;
    Fill(40);
    FTree.ScrolledTop := 100000;
    Paint;
    AssertTrue('precondition: both bars', FTree.HScroll.Visible and FTree.VScroll.Visible);
    Paint;
    FTree.ScrolledTop := 100000;
    Paint;
    AssertTrue('precondition: it opens', FTree.EditNode(N(38), -1));
    was := FTree.ScrolledTop;
    FTree.Items[40].Text := 'x';
    asked := FTree.Invalidations;
    Paint;
    AssertFalse('precondition: the bar has gone', FTree.HScroll.Visible);
    AssertTrue('precondition: and the view has moved up', FTree.ScrolledTop < was);
    AssertTrue('so it is painted again', FTree.Invalidations > asked);
    AssertTrue('the editor is still open', FTree.Editor.Visible);
    AssertTrue(FTree.GetCellRect(N(38), -1, r));
    AssertEquals('and in its row', r.Top, FTree.Editor.Top);
    asked := FTree.Invalidations;
    Paint;
    AssertEquals('once', asked, FTree.Invalidations);
    FTree.CancelEdit;
  end;
end;

{ Ten rows fill the view: only under a horizontal bar do they need the vertical one, which
  goes with it, and then what a tree is laid out from -- the right edge, mirrored -- moves. }
procedure TTreeRangeTest.TestWithoutEitherBarTheRowsGoToTheSide;
var
  asked: Integer;
  r: TRect;
begin
  FTree.BiDiMode := bdRightToLeft;
  FTree.Options := FTree.Options + [toEditable];
  Fill(9);
  Paint;
  AssertTrue('precondition: both bars', FTree.HScroll.Visible and FTree.VScroll.Visible);
  AssertTrue('precondition: it opens', FTree.EditNode(N(3), -1));
  FTree.Items[9].Text := 'x';
  asked := FTree.Invalidations;
  Paint;
  AssertFalse('precondition: neither', FTree.HScroll.Visible or FTree.VScroll.Visible);
  AssertEquals('precondition: no offset has changed', 0, FTree.ScrolledTop + FTree.ScrolledLeft);
  AssertTrue('it is painted again', FTree.Invalidations > asked);
  AssertTrue(FTree.DisplayRect(N(3), True, r));
  AssertEquals('and the editor is over its caption', r.Right, FTree.Editor.BoundsRect.Right);
end;

procedure TTreeRangeTest.TestTheWidestRowOutOfViewIsShortened;
var
  wide, got: Integer;
begin
  Fill(40);
  FTree.ScrolledTop := 100000;
  Paint;
  wide := FTree.RangeX;
  AssertTrue('precondition: the widest is in view', wide > FTree.Width);
  FTree.ScrolledTop := 0;
  Paint;
  AssertEquals('precondition: out of view it still counts', wide, FTree.RangeX);
  FTree.Items[40].Text := HALF_TEXT;
  Paint;
  got := FTree.RangeX;
  AssertTrue(Format('it counts as wide as it is now: %d, was %d', [got, wide]),
    (got < wide) and (got > FTree.Width));
  FTree.Items[40].Text := 'x';
  Paint;
  got := FTree.RangeX;
  AssertTrue('the bar has gone', not FTree.HScroll.Visible);
  { from here on it is kept as ever }
  FTree.Items[1].Text := WIDE_TEXT;
  Paint;
  FTree.ScrolledTop := 400;
  Paint;
  AssertEquals('a new widest row counts out of view too', wide, FTree.RangeX);
  FTree.ScrolledTop := 0;
  FTree.Items[1].Text := 'item 2';
  Paint;
  AssertEquals('and that one shortened', got, FTree.RangeX);
  AssertEquals('the rows in view are what counts now', Fresh, got);
end;

{ An item tells the tree of every change. Breaks when one that leaves the row as wide as it
  was, or wider, costs the range -- and a scrolled view its place. }
procedure TTreeRangeTest.TestAChangeOutOfViewThatNarrowsNothing;
var
  wide, i: Integer;
  it: TTyTreeNodeItem;
begin
  FTree.Options := FTree.Options + [toCheckSupport];
  FTree.Images := FRed;
  Fill(40);
  it := FTree.Items[40];
  it.CheckType := ctCheckBox;
  it.ImageIndex := 0;
  FTree.ScrolledTop := 100000;
  Paint;
  wide := FTree.RangeX;
  FTree.ScrolledTop := 0;
  FTree.ScrolledLeft := 30;
  Paint;
  for i := 0 to 4 do
  begin
    case i of
      0: it.CheckState := csChecked;
      1: it.ImageIndex := 0;                 { what it is }
      2: it.ImageIndex := -1;                { the slot is the list's, not the row's }
      3: it.Hint := 'a hint';
      4: it.Text := WIDE_TEXT + ' and more';
    end;
    Paint;
    if i = 4 then
      AssertTrue('longer: wider', FTree.RangeX > wide)
    else
      AssertEquals(Format('change %d: as wide as it was', [i]), wide, FTree.RangeX);
    AssertEquals(Format('change %d: the view stays where it is', [i]), 30, FTree.ScrolledLeft);
  end;
end;

{ What does narrow such a row, besides its text: the check box, the state image. }
procedure TTreeRangeTest.TestASlotOutOfViewComesAndGoes;
var
  wide, plain: Integer;
  it: TTyTreeNodeItem;
begin
  FTree.Options := FTree.Options + [toCheckSupport];
  FTree.StateImages := FStates;
  Fill(40);
  FTree.ScrolledTop := 100000;
  Paint;
  plain := FTree.RangeX;
  it := FTree.Items[40];
  it.CheckType := ctCheckBox;
  it.StateIndex := 0;
  Paint;
  wide := FTree.RangeX;
  AssertEquals('precondition: the box and the image', plain + 16 + ICON, wide);
  FTree.ScrolledTop := 0;
  Paint;
  AssertEquals('precondition: kept', wide, FTree.RangeX);
  it.StateIndex := -1;
  Paint;
  AssertEquals('without the state image', plain + 16, FTree.RangeX);
  it.CheckType := ctNone;
  Paint;
  AssertEquals('without the box', plain, FTree.RangeX);
end;

{ A tree can make a row when it paints it, and one that is higher than the others, or comes with
  an open branch, is a new layout in the middle of that paint. The range is kept all the same,
  and so is where it comes from. }
procedure TTreeRangeTest.TestARowMadeByThePaintKeepsIt;
var
  i, y, wide: Integer;
begin
  for i := 0 to 1 do
  begin
    FTexts.Clear;
    FTree.Clear;
    if i = 0 then
    begin
      FTree.Options := FTree.Options + [toVariableNodeHeight];
      FTree.OnMeasureItem := @HigherRow;
    end
    else
    begin
      FTree.Options := FTree.Options - [toVariableNodeHeight];
      FTree.OnMeasureItem := nil;
      FTree.OnInitNode := @InitOpen;
      FTree.OnInitChildren := @OneChild;
    end;
    FillVirtual(100);
    FTexts[2] := WIDE_TEXT;
    Paint;
    Paint;
    wide := FTree.RangeX;
    AssertTrue(Format('%d: precondition: a bar', [i]), wide > FTree.Width);
    y := 0;
    while y < 600 do
    begin
      Inc(y, 90);
      FTree.ScrolledTop := y;
      Paint;
      AssertEquals(Format('%d: scrolled to %d', [i, y]), wide, FTree.RangeX);
      AssertTrue(Format('%d: the bar is there', [i]), FTree.HScroll.Visible);
    end;
  end;
end;

{ ... in an item tree too, which then knows whose change narrows it: also in a paint that has
  made a row on the way, above the widest one or with that one out of view. }
procedure TTreeRangeTest.TestAnItemRowMadeByThePaintKeepsIt;
var
  i, wide: Integer;
begin
  for i := 0 to 1 do
  begin
    FTree.Items.Clear;
    FTree.Options := FTree.Options + [toVariableNodeHeight];
    FTree.OnMeasureItem := @HigherRow;
    Fill(60);
    FTree.Items[60].Text := 'row';
    FTree.Items[12].Text := WIDE_TEXT;
    FTree.ScrolledTop := 200;
    Paint;
    Paint;
    wide := FTree.RangeX;
    AssertTrue('precondition: a bar', wide > FTree.Width);
    if i = 0 then FTree.ScrolledTop := 180 else FTree.ScrolledTop := 700;
    Paint;
    AssertEquals(Format('%d: kept in a paint that makes rows', [i]), wide, FTree.RangeX);
    if i = 0 then FTree.ScrolledTop := 160 else FTree.ScrolledTop := 900;
    FTree.Items[12].Text := 'x';
    Paint;
    AssertTrue(Format('%d: narrower in such a paint', [i]), FTree.RangeX < FTree.Width);
  end;
end;

{ A text made for the room there is brings the bars, has less room and is short: nothing that
  narrows the range, or the bars would go, the text be long, the bars come, for ever. Over the
  sizes at which the rows just fit and around them. }
procedure TTreeRangeTest.TestATextThatDependsOnTheRoomSettles;
var
  w, h, k, kind, most, both: Integer;
  mirrored: Boolean;
begin
  FTree.OnGetText := @RoomText;
  FTree.RootNodeCount := 5;
  for kind := 0 to 1 do
    for mirrored := False to True do
    begin
      FByRoom := kind;
      if mirrored then FTree.BiDiMode := bdRightToLeft else FTree.BiDiMode := bdLeftToRight;
      most := 0;
      both := 0;
      for h := 49 to 57 do
        for w := 200 to 206 do
        begin
          FTree.SetBounds(0, 0, w, 2 * h);
          FTree.ShowRoot := not FTree.ShowRoot;   { nothing is known any more }
          for k := 1 to 2 do
          begin
            FTree.Invalidate;
            most := Max(most, PaintsToSettle);
            { a part of the window is uncovered: nobody has asked the tree for that }
            most := Max(most, PaintsToSettle);
          end;
          if Bars = 'HV' then Inc(both);
        end;
      AssertTrue(Format('text %d, mirrored %s: %d paints in a row',
        [FByRoom, BoolToStr(mirrored, True), most]), most <= 2);
      AssertTrue('precondition: some sizes have both bars', both > 5);
    end;
end;

{ ... and the bars do not come and go with each repaint, which would take the view back to the
  start. }
procedure TTreeRangeTest.TestSuchATextDoesNotMakeTheBarsComeAndGo;
var
  i, wide, kind: Integer;
begin
  FTree.OnGetText := @RoomText;
  for kind := 0 to 1 do
  begin
    FByRoom := kind;
    FTree.Clear;
    FTree.RootNodeCount := 5;
    { a width at which a text cut to the room is a pixel or two too wide for no bar }
    for i := 200 to 212 do
    begin
      FTree.SetBounds(0, 0, i, 100);
      FTree.ShowRoot := not FTree.ShowRoot;
      PaintsToSettle;
      if Bars = 'HV' then Break;
    end;
    AssertEquals('precondition: both bars', 'HV', Bars);
    wide := FTree.RangeX;
    FTree.ScrolledLeft := 5;
    for i := 1 to 4 do
    begin
      FTree.Invalidate;
      Paint;
      AssertEquals(Format('text %d, repaint %d: the bars', [FByRoom, i]), 'HV', Bars);
      AssertEquals('the range', wide, FTree.RangeX);
      AssertEquals('and the view', 5, FTree.ScrolledLeft);
    end;
  end;
end;

{ A handler that sets the caption of an item by the room, while the tree is painted -- before the
  row's own text, or after all of the tree. Its changes narrow nothing. }
procedure TTreeRangeTest.TestAnItemSetByTheRoomSettles;
var
  h, k, kind, most, both: Integer;
begin
  Fill(4);
  FTree.Items[4].Text := 'row';
  for kind := 0 to 2 do
  begin
    FTree.OnBeforeCellPaint := nil;
    FTree.OnAfterCellPaint := nil;
    case kind of
      0: FTree.OnBeforeCellPaint := @SetTextByRoom;
      1: FTree.OnAfterCellPaint := @SetTextByRoomAfter;
    else
      FTree.OnDrawNode := @SetTextByRoomAfter;
      FTree.Options := FTree.Options + [toOwnerDraw];
    end;
    most := 0;
    both := 0;
    for h := 96 to 116 do
    begin
      FTree.SetBounds(0, 0, 200, h);
      for k := 1 to 3 do
      begin
        FTree.Invalidate;
        most := Max(most, PaintsToSettle);
      end;
      if Bars = 'HV' then Inc(both);
    end;
    AssertTrue(Format('handler %d: %d paints in a row', [kind, most]), most <= 4);
    AssertTrue('precondition: some heights have both bars', (kind = 2) or (both > 5));
  end;
end;

{ What a handler of the paint shortens, or empties, before the row is painted or after, leaves
  the range; the next change from outside a paint is as any other. }
procedure TTreeRangeTest.TestWhatThePaintShortensNarrowsNothing;
var
  i, wide: Integer;
begin
  for i := 0 to 1 do
  begin
    FTree.Items.Clear;
    Fill(0);
    wide := FTree.RangeX;
    AssertTrue('precondition', FTree.HScroll.Visible);
    if i = 0 then FTree.OnBeforeCellPaint := @EmptyIt else FTree.OnAfterCellPaint := @EmptyItAfter;
    FTree.Invalidate;
    AssertTrue(Format('%d: it settles', [i]), PaintsToSettle <= 2);
    AssertEquals('precondition: emptied', '', FTree.Items[0].Text);
    FTree.OnBeforeCellPaint := nil;
    FTree.OnAfterCellPaint := nil;
    FTree.Invalidate;
    Paint;
    AssertEquals(Format('%d: the range stays', [i]), wide, FTree.RangeX);
    FTree.Items[0].Text := 'x';
    Paint;
    AssertFalse(Format('%d: from outside it narrows', [i]), FTree.HScroll.Visible);
    { and with every caption empty there is no row the range is from }
    FTree.Items[0].Text := '';
    Paint;
    Paint;
    AssertEquals('nothing is there', 0, FTree.RangeX);
    FTree.Items[0].Text := WIDE_TEXT;
    Paint;
    AssertEquals(Format('%d: wide again', [i]), wide, FTree.RangeX);
  end;
end;

{ The pointer rests where the horizontal bar comes. It has left the row then, which is lit no
  more, and with the bar gone it would be on the row again: no end, when that decides how wide
  the row is. A row that is bold while it is lit, with and without a paint event (which makes
  every change of the pointer repaint all of the tree), and a text made for the room. }
procedure TTreeRangeTest.TestTheBarUnderThePointerSettles;
var
  kind, i, fits: Integer;
  items: Boolean;
  what: string;
begin
  FCtl.LoadThemeCss(THEME_CSS + ' TyTreeNode:hover { font-weight: 700; }');
  FTree.HotTrack := True;
  { it fits, vertical bar and all, but not in bold }
  fits := (300 - 12 - 8) * 10 div FTenW;
  for items := False to True do
    for kind := 0 to 2 do
    begin
      what := Format('items %s, %d', [BoolToStr(items, True), kind]);
      FTree.OnAfterCellPaint := nil;
      FTree.OnBeforeCellPaint := nil;
      FTree.OnGetText := nil;
      FTree.XMouseLeave;
      FTree.Items.Clear;
      FTree.Clear;
      FTexts.Clear;
      if kind = 2 then
      begin
        FTree.SetBounds(0, 0, 200, 100);
        FByRoom := 0;
      end
      else
        FTree.SetBounds(0, 0, 300, 200);
      if items then
      begin
        Fill(30);
        FTree.Items[30].Text := 'row';
        if kind < 2 then FTree.Items[9].Text := StringOfChar('w', fits)
        else while FTree.Items.Count > 5 do FTree.Items.DeleteItem(FTree.Items[5]);
        if kind = 2 then FTree.OnBeforeCellPaint := @SetTextByRoom;
      end
      else
      begin
        FillVirtual(30);
        FTexts[9] := StringOfChar('w', fits);
        if kind = 2 then
        begin
          FTree.OnGetText := @RoomText;
          FTree.RootNodeCount := 5;
        end;
      end;
      if kind = 1 then FTree.OnAfterCellPaint := @NothingAfter;
      if (kind = 2) and not items then FTree.OnAfterCellPaint := @NothingAfter;
      Paint;
      if kind < 2 then AssertFalse(what + ': precondition: it fits', FTree.HScroll.Visible);
      i := PointerPaints(FTree.Height - 6);
      AssertTrue(Format('%s: %d paints', [what, i]), i <= 6);
      AssertTrue(what + ': precondition: a bar has come', FTree.HScroll.Visible);
    end;
end;

{ A virtual tree has no items to tell it of a change. Its range stays, as it did before #748,
  whatever is repainted or scrolled, until the layout is a new one -- and no row out of view is
  asked for its text. }
procedure TTreeRangeTest.TestAVirtualTreeNarrowsWithANewLayout;
var
  i, wide, asked: Integer;
  node: PTyTreeNode;
begin
  FillVirtual(100);
  FTree.HasChildren[FTree.GetFirst] := True;
  FTree.OnInitChildren := @OneChild;
  for i := 0 to 4 do
  begin
    FTexts[4] := WIDE_TEXT;
    FTree.ScrolledTop := 0;
    Paint;
    wide := FTree.RangeX;
    AssertTrue('precondition', wide > FTree.Width);
    FTexts[4] := 'x';
    FTree.Invalidate;
    Paint;
    AssertEquals(Format('%d: Invalidate leaves it', [i]), wide, FTree.RangeX);
    FTree.ScrolledTop := 60;
    asked := FTree.TextsAsked;
    Paint;
    asked := FTree.TextsAsked - asked;
    AssertTrue(Format('%d: the rows in view are asked for (%d)', [i, asked]), asked <= 11);
    AssertEquals(Format('%d: so does scrolling', [i]), wide, FTree.RangeX);
    node := FTree.GetFirst;
    case i of
      0: FTree.Expanded[node] := True;
      1: FTree.Expanded[node] := False;
      2: begin FTexts.Add('new'); FTree.AddChild(nil); end;
      3: FTree.DeleteNode(FTree.GetLastChild(nil));
      4: FTree.NodeVisible[FTree.GetLastChild(nil)] := False;
    end;
    AssertEquals(Format('%d: a new layout keeps the view where it is', [i]), 60, FTree.ScrolledTop);
    Paint;
    AssertTrue(Format('%d: and narrows it', [i]), FTree.RangeX < FTree.Width);
  end;
end;

{ The text of a row that is read when it is painted: a long one meanwhile, and Invalidate. }
procedure TTreeRangeTest.TestALoadingTextNarrowsWithANewLayout;
var
  wide: Integer;
begin
  FillVirtual(4);
  FTree.OnGetText := @LoadingText;
  Paint;
  wide := FTree.RangeX;
  AssertTrue('precondition: the long one was there', wide > FTree.Width);
  AssertTrue('it settles', PaintsToSettle <= 2);
  AssertEquals('the range is that of the long one', wide, FTree.RangeX);
  FTree.Invalidate;
  Paint;
  AssertEquals('after Invalidate too', wide, FTree.RangeX);
  FTexts.AddObject('new', Self);
  FTree.AddChild(nil);
  PaintsToSettle;
  AssertFalse('a new layout measures what is there', FTree.HScroll.Visible);
end;

{ A row that is wider while the pointer lights it widens the range, and leaves it. }
procedure TTreeRangeTest.TestARowLitWideLeavesTheRangeWide;
var
  plain, lit: Integer;
begin
  FCtl.LoadThemeCss(THEME_CSS + ' TyTreeNode:hover { font-weight: 700; }');
  FTree.HotTrack := True;
  Fill(4);
  Paint;
  plain := FTree.RangeX;
  FTree.XMouseMove([], 20, MidY(N(4)));
  Paint;
  lit := FTree.RangeX;
  AssertTrue('precondition: bold is wider', lit > plain);
  FTree.XMouseMove([], 20, MidY(N(0)));
  Paint;
  AssertEquals('the bar does not follow the pointer', lit, FTree.RangeX);
  FTree.Invalidate;
  Paint;
  AssertEquals('nor any repaint', lit, FTree.RangeX);
  FTree.Items[4].ImageIndex := 0;
  Paint;
  AssertEquals('a change of the item measures it again', plain, FTree.RangeX);
end;

procedure TTreeRangeTest.TestAnotherRowChangesNothing;
var
  wide, asked, usual: Integer;
begin
  Fill(40);
  FTree.ScrolledTop := 100000;
  Paint;
  wide := FTree.RangeX;
  FTree.ScrolledTop := 0;
  Paint;
  usual := FTree.TextsAsked;
  FTree.Invalidate;
  Paint;
  usual := FTree.TextsAsked - usual;
  FTree.Items[3].Text := 'x';          { in view }
  FTree.Items[30].Text := 'x';         { out of view }
  asked := FTree.TextsAsked;
  Paint;
  AssertEquals('the widest is what it was', wide, FTree.RangeX);
  AssertEquals('and is not measured for it', usual, FTree.TextsAsked - asked);
end;

procedure TTreeRangeTest.TestOneOfTwoAsWideIsShortened;
var
  wide, i: Integer;
begin
  Fill(4);
  FTree.Items[1].Text := WIDE_TEXT;
  Paint;
  wide := FTree.RangeX;
  FTree.Items[4].Text := 'x';
  Paint;
  AssertEquals('the other one is as wide', wide, FTree.RangeX);
  FTree.Items[4].Text := WIDE_TEXT;
  Paint;
  FTree.Items[1].Text := 'x';
  Paint;
  AssertEquals('whichever of them it was', wide, FTree.RangeX);
  for i := 0 to 4 do FTree.Items[i].Text := 'x';
  Paint;
  AssertTrue('neither any more', FTree.RangeX < FTree.Width);
end;

procedure TTreeRangeTest.TestAnEmptyCaptionCountsAsNothing;
var
  got: Integer;
begin
  Fill(4);
  FTree.Items[4].Text := '';
  Paint;
  got := FTree.RangeX;
  AssertFalse('no bar', FTree.HScroll.Visible);
  AssertEquals(Fresh, got);
end;

procedure TTreeRangeTest.TestAnotherRowGrowsMeanwhile;
var
  wide, got: Integer;
begin
  Fill(4);
  wide := FTree.RangeX;
  FTree.Items[4].Text := 'x';
  FTree.Items[2].Text := WIDE_TEXT + ' and more';
  Paint;
  got := FTree.RangeX;
  AssertTrue('wider', got > wide);
  AssertEquals(Fresh, got);
  FTree.Items[2].Text := 'x';
  Paint;
  AssertFalse('and that one is what it is held to now', FTree.HScroll.Visible);
end;

procedure TTreeRangeTest.TestInsideAnUpdate;
var
  wide, got, i: Integer;
begin
  Fill(40);
  for i := 0 to 1 do
  begin
    FTree.Items[40].Text := WIDE_TEXT;
    FTree.ScrolledTop := 100000;
    Paint;
    wide := FTree.RangeX;
    AssertTrue('precondition', wide > FTree.Width);
    if i = 1 then FTree.ScrolledTop := 0;   { the widest row is out of view }
    Paint;
    FTree.BeginUpdate;
    try
      FTree.Items[40].Text := 'x';
      Paint;   { a window may be uncovered at any time }
    finally
      FTree.EndUpdate;
    end;
    Paint;
    got := FTree.RangeX;
    AssertTrue('narrower after it', got < wide);
    AssertFalse('without a bar', FTree.HScroll.Visible);
    AssertEquals(Fresh, got);
  end;
end;

{ During an update a change is not repainted, but a part of the window may be uncovered. }
procedure TTreeRangeTest.TestAPartOfTheViewDecidesNothing;
var
  wide: Integer;
  b: TBitmap;
begin
  Fill(4);
  FTree.Items[2].Text := HALF_TEXT;
  Paint;
  wide := FTree.RangeX;
  b := TBitmap.Create;
  try
    b.SetSize(FTree.Width, FTree.Height);
    FTree.BeginUpdate;
    try
      FTree.Items[4].Text := 'x';
      { the first row is uncovered meanwhile: this paint does not measure the others }
      IntersectClipRect(b.Canvas.Handle, 0, 0, FTree.Width, 10);
      FTree.XPaint(b.Canvas);
      AssertEquals('not from the one row it has painted', wide, FTree.RangeX);
    finally
      FTree.EndUpdate;
    end;
  finally
    b.Free;
  end;
  Paint;
  AssertTrue('narrower after it', FTree.RangeX < wide);
  AssertTrue('and that of the next widest', FTree.HScroll.Visible);
end;

{ The range is that of the widest row seen: going up and down it must not come and go. }
procedure TTreeRangeTest.TestScrollingAloneKeepsIt;
var
  wide, i: Integer;
begin
  Fill(40);
  FTree.ScrolledTop := 100000;
  Paint;
  wide := FTree.RangeX;
  AssertTrue('precondition', wide > FTree.Width);
  for i := 9 downto 0 do
  begin
    FTree.ScrolledTop := i * 60;
    Paint;
    AssertEquals(Format('at %d', [i * 60]), wide, FTree.RangeX);
  end;
end;

{ Deleted, hidden, under a collapsed node: the layout is another one, and measured anew. A new
  node may even have the memory of the one that has gone. }
procedure TTreeRangeTest.TestTheRowTheWidestWasIsGone;
var
  i: Integer;
begin
  Fill(4);
  FTree.NodeVisible[N(4)] := False;
  Paint;
  AssertFalse('hidden', FTree.HScroll.Visible);
  FTree.NodeVisible[N(4)] := True;
  Paint;
  FTree.NodeVisible[N(4)] := False;
  FTree.Items[4].Text := WIDE_TEXT + ' and more';
  Paint;
  AssertFalse('hidden, and changed since', FTree.HScroll.Visible);
  FTree.NodeVisible[N(4)] := True;
  Paint;
  AssertTrue('shown', FTree.HScroll.Visible);
  FTree.Items.DeleteItem(FTree.Items[4]);
  Paint;
  AssertFalse('deleted', FTree.HScroll.Visible);
  FTree.Items.Clear;
  FillVirtual(5);
  FTexts[4] := WIDE_TEXT;
  Paint;
  AssertTrue('precondition', FTree.HScroll.Visible);
  FTree.DeleteNode(FTree.GetLastChild(nil));
  for i := 1 to 3 do
  begin
    FTexts.Add('new');
    FTree.AddChild(nil);
  end;
  FTexts[4] := 'new';
  Paint;
  AssertFalse('deleted from a virtual tree', FTree.HScroll.Visible);
end;

{ From right to left the editor goes with the content, and so with a view that is taken back
  because there is less to scroll to. }
procedure TTreeRangeTest.TestAnOpenEditorGoesWithTheView;
var
  right: Integer;
begin
  FTree.BiDiMode := bdRightToLeft;
  FTree.Options := FTree.Options + [toEditable];
  FTree.Indent := 60;
  FTree.ShowRoot := True;
  Fill(4);
  AssertTrue('precondition: it opens', FTree.EditNode(N(1), -1));
  right := FTree.Editor.BoundsRect.Right;
  FTree.HScroll.Position := 30;
  AssertEquals('precondition: it has gone with the content', right + 30,
    FTree.Editor.BoundsRect.Right);
  FTree.Items[4].Text := 'x';
  Paint;
  AssertEquals('precondition: nothing to scroll any more', 0, FTree.ScrolledLeft);
  AssertTrue('it is open still', FTree.Editor.Visible);
  AssertEquals('and back over its caption', right, FTree.Editor.BoundsRect.Right);
end;

procedure TTreeRangeTest.TestInColumnsTheColumnsDecide;
begin
  Fill(4);
  (FTree.Header.Columns.Add as TTyColumn).Width := 120;
  (FTree.Header.Columns.Add as TTyColumn).Width := 280;
  Paint;
  AssertEquals(400, FTree.RangeX);
  FTree.Items[4].Text := 'x';
  Paint;
  AssertEquals('their width, whatever the captions are', 400, FTree.RangeX);
  FTree.HScroll.Position := 50;
  FTree.Items[2].Text := WIDE_TEXT;
  Paint;
  AssertEquals(400, FTree.RangeX);
  AssertEquals(50, FTree.ScrolledLeft);
end;

{ The cost. A change of a caption measures nothing, and the next paint asks for the texts it
  paints and for that of the row that was the widest -- however many have changed, and that one
  every time. }
procedure TTreeRangeTest.TestChangingEveryCaptionAsksForOneRowMore;
const
  MANY = 3000;
var
  i, k, asked, usual: Integer;
begin
  Fill(MANY);
  FTree.ScrolledTop := 100000;
  Paint;
  AssertTrue('precondition: the widest has been seen', FTree.RangeX > FTree.Width);
  FTree.ScrolledTop := 0;
  Paint;
  usual := FTree.TextsAsked;
  FTree.Invalidate;
  Paint;
  usual := FTree.TextsAsked - usual;
  AssertTrue(Format('precondition: a paint asks for the rows in view (%d)', [usual]),
    (usual >= 9) and (usual <= 11));
  asked := FTree.TextsAsked;
  for k := 1 to 3 do
    for i := MANY downto 0 do FTree.Items[i].Text := 'changed ' + IntToStr(k);
  AssertEquals('no text is asked for while they change', asked, FTree.TextsAsked);
  Paint;
  AssertEquals('the next paint asks for one more than it always does', usual + 1,
    FTree.TextsAsked - asked);
  AssertFalse('and has the range right', FTree.HScroll.Visible);
  asked := FTree.TextsAsked;
  FTree.Invalidate;
  Paint;
  AssertEquals('and the one after for what it always does', usual, FTree.TextsAsked - asked);
end;

initialization
  RegisterTest(TTreeMirroredScrollTest);
  RegisterTest(TTreeRangeTest);
  RegisterTest(TTreeStateImageTest);
  RegisterTest(TTreeWideIconTest);
  RegisterTest(TTreeBeforeCellPaintTest);
  RegisterTest(TTreeNodeHintTest);
  RegisterTest(TTreeSaveLoadTest);
  RegisterTest(TTreeSortTypeTest);
  RegisterTest(TTreeMultiSelectStyleTest);
  RegisterTest(TTreeSelectFromCodeTest);
  RegisterTest(TTreeAutoFitTest);
  RegisterTest(TTreeCutTextTest);
end.
