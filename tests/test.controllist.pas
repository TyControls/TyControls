unit test.controllist;
{$mode objfpc}{$H+}

{ TTyControlList (#483): the virtual list whose rows are painted from one designed item.
  Geometry of the three layouts, scrolling, the selection (single, Ctrl, Shift, all), the
  keyboard, the row events and states, the row cache, the template's controls painted per row
  (shown, hidden, enabled per item), the button that reports its row, the token views, the
  form file in the designer's shape and at run time, and the designer's item area. }

interface

uses
  {$IFDEF LCLWin32}Windows,{$ENDIF}
  Classes, SysUtils, Types, Math, Graphics, Controls, ExtCtrls, StdCtrls, LCLType, LCLIntf,
  LMessages, Forms, fpcunit, testregistry,
  tyControls.Types, tyControls.Controller, tyControls.Base, tyControls.TyLabel,
  tyControls.Button, tyControls.ScrollBar, tyControls.Image, tyControls.Panel,
  tyControls.ControlList, tyControls.Form, BGRABitmap, BGRABitmapTypes;

type
  { #790 }
  TControlListButtonOnTitleBarTest = class(TTestCase)
  published
    { A button of the tool button kind builds its style classes itself. }
    procedure TestAToolButtonTakesTheInkOfWhatItIsOn;
  end;

  TCLProbe = class(TTyControlList)
  public
    procedure Down(X, Y: Integer; AShift: TShiftState = []);
    procedure Up(X, Y: Integer; AShift: TShiftState = []);
    procedure ClickAt(X, Y: Integer; AShift: TShiftState = []);
    procedure Move(X, Y: Integer);
    procedure Leave;
    procedure Key(AKey: Word; AShift: TShiftState = []);
    procedure Wheel(ADelta: Integer);
    function Hint(X, Y: Integer; out ARect: TRect): string;
    function ItemCentre(AIndex: Integer): TPoint;
    function Allowed(AClass: TClass): Boolean;
    function DesignArea: TRect;
    procedure Focus;
    procedure LoseCapture;
    function BasePressed: Boolean;
  end;

  TControlListTest = class(TTestCase)
  private
    FForm: TForm;
    FCtl: TTyStyleController;
    FLog: TStringList;
    FDrawn: TStringList;
    FClickIndex: Integer;
    FClicks: Integer;
    FShape: TShape;
    FBtn: TControl;
    function NewList(AW: Integer = 300; AH: Integer = 200): TCLProbe;
    function Shot(AList: TTyCustomControlList): TBitmap;
    procedure NoteBefore(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure NoteChange(Sender: TObject);
    procedure NoteItemClick(Sender: TObject);
    procedure NoteDblClick(Sender: TObject);
    procedure NoteButtonClick(Sender: TObject);
    procedure OddItemsOff(Sender: TObject; AIndex: Integer; var AEnabled: Boolean);
    procedure HideOnOdd(Sender: TObject; AIndex: Integer; AControl: TControl; var AVisible: Boolean);
    procedure DisableOnOdd(Sender: TObject; AIndex: Integer; AControl: TControl; var AEnabled: Boolean);
    procedure CaptionPerRow(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure ItemHint(Sender: TObject; AIndex: Integer; var AHint: string);
    procedure LoseOnItemClick(Sender: TObject);
    procedure NotePressed(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestDefaults;
    procedure TestSingleColumnGeometry;
    procedure TestMarginsSeparateTheItems;
    procedure TestItemAtPosIsTheInverseOfItemRect;
    procedure TestMultiTopToBottomFillsRows;
    procedure TestMultiLeftToRightFillsColumnsAndScrollsSideways;
    procedure TestNoItemWidthMeansOneColumn;
    procedure TestScrollRangeOfAHundredThousandItems;
    procedure TestItemIndexScrollsIntoViewAndFiresOnChange;
    procedure TestItemCountClampsItemIndexAndClearsSelection;
    procedure TestKeyboardInOneColumn;
    procedure TestKeyboardInAGrid;
    procedure TestKeyboardSkipsDisabledItems;
    procedure TestClickSelectsAndReportsTheItem;
    procedure TestMultiSelectCtrlAndShift;
    procedure TestShiftArrowExtendsFromTheAnchor;
    procedure TestSelectAllAndClearOnAHundredThousand;
    procedure TestWheelScrollsOneItemOrPixels;
    procedure TestHotItemFollowsThePointer;
    procedure TestItemStates;
    procedure TestBeforeDrawItemOnlyForVisibleItems;
    procedure TestRowCacheScrollRendersOnlyNewRows;
    procedure TestRowCacheHoverRendersTwoRows;
    procedure TestAWiderRowCostsNoCopyOfTheOldOne;
    procedure TestInvalidateAndUpdateItemDropTheirRows;
    procedure TestTemplateControlPaintedInEveryRow;
    procedure TestOnShowControlHidesPerItem;
    procedure TestOnEnableControlIsPerItemAndRestored;
    procedure TestSelectedItemIsFilledAndLabelTakesItsInk;
    procedure TestPaintingLeavesTheTemplateUnchanged;
    procedure TestRvDesktopFontLabel;
    procedure TestPaintedLabelsStillHearTheirFonts;
    procedure TestSelectionColorsAreTokenViews;
    procedure TestItemColorIsATokenView;
    procedure TestDisabledItemIsFaded;
    procedure TestButtonClickReportsItsRow;
    procedure TestLostCaptureLeavesNoButtonPressed;
    procedure TestReleaseElsewhereClicksNothing;
    procedure TestPressCancelledWhenRowChanges;
    procedure TestReleaseRechecksRowEnabled;
    procedure TestLeaveRestoresListCursor;
    procedure TestADisabledItemTakesNoClick;
    procedure TestDoubleClickOnAnItem;
    procedure TestButtonLooksHotOnlyInTheHotRow;
    procedure TestHintPerItemAndControl;
    procedure TestTemplateFollowsTheItemWidth;
    procedure TestAutoSizedLabelFollowsItsCaption;
    procedure TestOnlyGraphicControlsAreAccepted;
    procedure TestDesignerItemAreaAndInternalBars;
    procedure TestFormFileRoundTripPutsControlsInTheItem;
    procedure TestAddControlToItem;
  end;

  { #715: the item's controls keep their distance to the item's edges, as on any container.
    Every form here is read from text, the way an application gets it. }
  TControlListAnchorTest = class(TTestCase)
  private
    FList: TList;
    FCaption: string;
    { A form with a list of ten items on it, AListProps in the list, AItem its controls. }
    function LoadForm(const AListProps, AItem: string; AClass: TComponentClass = nil): TForm;
    function ListOf(AForm: TForm): TTyControlList;
    function Part(AForm: TForm; const AName: string): TControl;
    { The item as it is laid out now, painted or not. }
    function ItemW(AForm: TForm): Integer;
    function ItemH(AForm: TForm): Integer;
    procedure CheckRight(const AWhat: string; AForm: TForm; const AName: string;
      ADistance, AWidth: Integer);
    procedure CheckBothSides(const AWhat: string; AForm: TForm; const AName: string;
      ALeft, ARight: Integer);
    procedure FillCaption(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestRightAnchorsFollowTheListsWidth;
    procedure TestBottomAnchorsFollowTheItemHeight;
    procedure TestADesignedItemWidthIsTheItem;
    procedure TestMarginsAreNotPartOfTheDesignedItem;
    procedure TestDesignedAtAnotherResolution;
    procedure TestScaledForm;
    procedure TestScaledFormAfterAPaint;
    procedure TestScaledDownAndUpAgain;
    procedure TestTheListsWidthMayChangeWhileTheFormLoads;
    procedure TestScaledWhileTheFormLoads;
    procedure TestHiddenWhileTheFormLoads;
    procedure TestControlsAddedByAnInheritedForm;
    procedure TestAlignAndAutoSizeAsBefore;
    procedure TestTemplateBuiltInCode;
    procedure TestAlignSetInCodeTakesEffect;
    procedure TestBoundsSetInCodeStayWhereTheyArePut;
    procedure TestWrittenAtRunTimeAndReadBack;
    procedure TestTheDesignerKeepsThePositions;
  end;

  { The mouse of a list, as the user has it. }
  TRowList = class(TTyControlList)
  public
    procedure Down(X, Y: Integer);
    procedure Up(X, Y: Integer);
    procedure Press(X, Y: Integer);
    procedure MoveTo(X, Y: Integer);
    function HintZone(X, Y: Integer): TRect;
  end;

  { #715: a list whose rows do not all have the same layout, because the handler that fills the
    template shows, hides or moves its controls. }
  TControlListRowLayoutTest = class(TTestCase)
  private
    FForm: TForm;
    FList: TTyControlList;
    FImage: TShape;         // alLeft, 60 wide; hidden in the odd rows
    FText: TTyLabel;        // alClient
    FButton: TTyControlListButton;
    FSeen: array[0..99] of string;   // the bounds each row was last painted with
    FPainted: Integer;
    FLayouts: Integer;
    FPressed: Integer;      // the button's own X of the last press
    FReleased: Integer;     // and of the last release
    FFlip: Boolean;         // the data changed: the odd rows show the image now
    FLabel: TLabel;
    FAnswers: array[0..99] of Boolean;
    procedure HideOnOddOrFlipped(Sender: TObject; ACanvas: TCanvas; Index: Integer;
      ARect: TRect; AState: TOwnerDrawState);
    procedure HideWhenSelected(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure FillLabel(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure ShowLabelOnOdd(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure WidthByIndex(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure AskWhilePainting(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure NoteRelease(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer);
    procedure HideOnOdd(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure ButtonWhenHot(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure FillOnly(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure NoteBounds(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure OffOnOdd(Sender: TObject; AIndex: Integer; AControl: TControl;
      var AEnabled: Boolean);
    procedure CountLayout(Sender: TWinControl; Control: TControl; var NewLeft, NewTop, NewWidth,
      NewHeight: Integer; var AlignRect: TRect; AlignInfo: TAlignInfo);
    procedure NotePress(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer);
    procedure Paint;
    { The control the list finds AX pixels from the start of a row, on its middle line. }
    function At(AIndex, AX: Integer): TControl;
    procedure CheckRows(const AWhat: string; AFirst, ALast: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestEveryRowIsLaidOutFromItsOwnState;
    procedure TestOneRowPaintedAloneIsLaidOutTheSame;
    procedure TestAControlIsFoundWhereItsRowShowsIt;
    procedure TestARowThatWasNotPaintedYetIsFoundRight;
    procedure TestALayoutThatFollowsTheRowsState;
    procedure TestAPressReachesTheButtonAtItsPlaceInTheRow;
    procedure TestTheHintZoneIsTheControlsPlaceInTheRow;
    procedure TestARemovedControlIsForgotten;
    procedure TestFillingTheRowsAsksForNoLayout;
    procedure TestScalingLaysTheItemOutNoMoreThanNeeded;
    procedure TestWhatIsKeptGoesWithTheRowsPicture;
    procedure TestTheSelectedRowHasItsOwnLayout;
    procedure TestAControlThatComesBackElsewhere;
    procedure TestRowsLaidOutAlikeAreNotPaintedForAnAnswer;
    procedure TestAControlOfAnotherWidthInEachRow;
    procedure TestAHandlerMayAskWhileARowIsPainted;
  end;

  { #715: each row stands for itself, whatever was painted before it, and what the application
    sets stays set. FC are the controls of the item, in the order they were added. }
  TControlListRowsApartTest = class(TTestCase)
  private
    FForm: TForm;
    FList: TRowList;
    FC: array[0..9] of TControl;
    FCount: Integer;
    FMode: string;          // what Fill does, see there
    FHide: Integer;         // the control the odd rows hide, -1 for none
    FSeen: array[0..99] of string;
    FBad, FReads: string;
    FMoveX, FPainted: Integer;
    FUpright: Boolean;      // the first control has to be above, or left of, the second
    FWraps: Boolean;        // the second is a label that has to be as high as its lines
    FTwinSets: string;      // what FillTwins sets in every row
    FAnchors: TAnchors;     // of the control that NoteTheArithmetic looks at
    FScale: Integer;        // 96 or 144, by which its distances count
    FFromRight, FFromBottom: Integer;
    FGrows: Boolean;        // the last row has three lines
    FShownByOdd: Boolean;   // the even rows hide it
    FAsks: Integer;         // which question EnableAndAsk asks
    FDepth, FDeepest: Integer;
    FWritten: string;
    procedure NewList;
    procedure Take(AControl: TControl);
    function AddLabel(ALeft, ATop, AWidth, AHeight: Integer): TTyLabel;
    function AddShape(ALeft, ATop, AWidth, AHeight: Integer): TShape;
    procedure Fill(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure Note(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure NoteMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure SetAfter(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure PaintInManyOrders;
    function At(AIndex, AX: Integer): TControl;
    { The first control is hidden when the row is even, the second is its twin that always shows. }
    procedure FillTwins(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure NoteTwins(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure FillByTheArithmetic(Sender: TObject; ACanvas: TCanvas; Index: Integer;
      ARect: TRect; AState: TOwnerDrawState);
    procedure NoteTheArithmetic(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    { Row 0 hides the first control, row 1 the second, the others none. }
    procedure FillInTurn(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    { The same, and row 0 makes them. }
    procedure MakeAndFillInTurn(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    { Row 0 shows the second control only, row 1 the others, the last row all of them. }
    procedure ShowInParts(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure ShowAll(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    { The Tags of the controls as they stand from the left or from the top; the last row's. }
    function OrderIn(AParent: TWinControl): string;
    procedure ReadTheOrder(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    { FBad when the controls that show do not stand in the order they were added in. }
    procedure NoteTheTurns(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure SpaceAfter(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure FreeWhenHot(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    { OnChangeBounds of the second control, once: frees the third; raises. }
    procedure FreeTheNext(Sender: TObject);
    procedure RaiseOnce(Sender: TObject);
    { After row 1, before its controls go back: the second one gets FreeTheNext. }
    procedure FreeAsTheyGoBack(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure EnableAndAsk(Sender: TObject; AIndex: Integer; var AEnabled: Boolean);
    procedure WriteOnTheWay(Sender: TObject; AIndex: Integer; AControl: TControl;
      var AVisible: Boolean);
    { The list as it is written to a form file, and one property of one of its controls there. }
    function WrittenText: string;
    function Written(const AName, AProp: string): string;
    procedure Rescale(AFrom, ATo: Integer);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestATallRowLeavesTheOthersAlone;
    procedure TestAlignedControlsKeepTheirOrder;
    procedure TestControlsAddedOneByOneComeInTheirOrder;
    procedure TestTheOrderIsThatOfAPanel;
    procedure TestCodeMayChangeTheOrder;
    procedure TestAHandlerMayReadTheTemplate;
    procedure TestWhatAHandlerSetsIsKept;
    procedure TestAHandlerReadsTheSameItemInEveryRow;
    procedure TestATallRowIsNotScaledIntoTheItem;
    procedure TestQuestionsKeepNothing;
    procedure TestAMoveReachesTheButtonAtItsPlaceInTheRow;
    procedure TestARowToBePaintedAgainAnswersForItself;
    procedure TestWhatIsSetAfterARowIsKept;
    procedure TestAWrappingLabelIsAsHighAsItsWidthMakesIt;
    procedure TestScaledBeforeTheFirstPainting;
    procedure TestATallRowIsNotWrittenIntoTheForm;
    procedure TestAControlHiddenOutsideTheRows;
    procedure TestTheItemMayChangeWhileARowIsPainted;
    procedure TestAGrowingControlKeepsItsPlace;
    procedure TestAControlAddedLater;
    procedure TestBoundsSetInAnItemOfAnotherSize;
    procedure TestAControlThatSizesItselfAndTellsNobody;
    procedure TestAWrappingLabelBesideAnImageOfTheRowsWidth;
    procedure TestQuestionsUseWhatIsThere;
    procedure TestTheFirstRowAfterAnotherSize;
    procedure TestAHiddenControlFollowsTheItem;
    procedure TestAHiddenControlIsScaledLikeOneThatShows;
    procedure TestAHiddenControlHasItsTurn;
    procedure TestAControlAddedLaterHasItsTurnHiddenOrNot;
    procedure TestAControlAddedBeforeTheFirstPainting;
    procedure TestControlsMadeByTheFirstRow;
    procedure TestAHandlerReadsAHiddenControl;
    procedure TestAControlPutInAgainIsANewOne;
    procedure TestAControlSentToTheOtherSide;
    procedure TestAnEnableHandlerMayAskAboutItsRow;
    procedure TestMovedJustBeforeTheItemIsResized;
    procedure TestAnAutoSizedControlHeldAtBothSides;
    procedure TestALayoutPropertySetAfterARow;
    procedure TestAControlMayGoWhileTheOthersGoBack;
    procedure TestAHiddenControlStaysHiddenWhenALayoutFails;
    procedure TestEveryAnchorSetByTheArithmetic;
    procedure TestAHandlerMayFreeTheButtonUnderThePointer;
    procedure TestWritingWhileARowIsPainted;
  end;

  { What the list does around the application's handlers: an exception in one, a question asked
    in one, OnResize; and what it leaves behind when it is freed. }
  TControlListHandlersTest = class(TTestCase)
  private
    FForm: TForm;
    FList: TRowList;
    FLabel: TTyLabel;
    FOther: TShape;
    FRaiseIn: string;       // the event that raises, once, for item 2
    FHideOdd: Boolean;      // the odd rows hide FOther
    FFilled: Integer;       // OnBeforeDrawItem for item 2
    FAsk: string;           // what the handlers of the questions ask
    FDepth, FDeepest: Integer;
    FInside: string;        // the answers they got
    FResizes: string;       // what OnResize found
    FRepaints: Integer;     // how often TurnOffAndRepaint still paints
    procedure MayRaise(const AEvent: string; AIndex: Integer);
    procedure Before(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure After(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure ShowMayRaise(Sender: TObject; AIndex: Integer; AControl: TControl;
      var AVisible: Boolean);
    procedure TurnOffAndRepaint(Sender: TObject; AIndex: Integer; AControl: TControl;
      var AVisible: Boolean);
    procedure Ask(AIndex: Integer; AControl: TControl);
    procedure ShowAndAsk(Sender: TObject; AIndex: Integer; AControl: TControl;
      var AVisible: Boolean);
    procedure EnableAndAsk(Sender: TObject; AIndex: Integer; AControl: TControl;
      var AEnabled: Boolean);
    procedure EnableItemAndAsk(Sender: TObject; AIndex: Integer; var AEnabled: Boolean);
    procedure NoteSize(Sender: TObject);
    { Paints; True: a handler raised. }
    function PaintRaises: Boolean;
    procedure ForgetTheDepth;
    function RedInItem2: Integer;
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAFreedListLeavesNoPictures;
    procedure TestWithoutARowCacheNoPictureIsKept;
    procedure TestTheRowCacheTurnedOffInARepaintFromAHandler;
    procedure TestARowThatRaisedIsDrawnAgain;
    procedure TestARowThatRaisedForAnAnswerIsDrawnAgain;
    procedure TestTheUsualAnswerInsideOnShowControl;
    procedure TestTheUsualAnswerInsideOnEnableControl;
    procedure TestTheUsualAnswerInsideOnEnableItem;
    procedure TestAnotherQuestionInsideAHandlerRaisesItsEvent;
    procedure TestNoChainOfQuestionsIsEndless;
    procedure TestAQuestionInsideAHandlerPaintsTheRowRight;
    procedure TestARepaintInsideAHandlerDrawsTheRowsRight;
    procedure TestOnResizeFindsTheNewLayout;
    procedure TestAThemeWithAnotherPaddingMovesTheItems;
  end;

  { #729: the controls in the item are drawn with the list's controller, as the children of any
    themed container are. FA makes a button green, FB makes it red. }
  TControlListControllerTest = class(TTestCase)
  private
    FForm: TForm;
    FA, FB: TTyStyleController;
    FList: TTyControlList;
    FButton: TTyControlListButton;
    FLabel: TTyLabel;
    { The colour of the button in the second row, as the list paints it now: 'green', 'red' or
      'other'. }
    function Painted: string;
    procedure CheckBoth(const AWhat: string; AController: TTyStyleController;
      const AColor: string);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestTheItemFollowsTheList;
    procedure TestTheItemFollowsTheListsContainer;
    procedure TestTheItemFollowsThroughAPlainPanel;
    procedure TestAFreedControllerIsLeft;
    procedure TestAControlMayHaveItsOwnController;
    procedure TestAThemeChangeReachesTheItem;
    procedure TestInTheDesigner;
    procedure TestReadFromAForm;
    procedure TestTheControlsOutliveTheList;
  end;

  { #731: a row is laid out as it is in a list that has only this one, whatever the rows painted
    before it set, at any size of the list. FC is the control the rows change, FD stands beside
    it. }
  TControlListRowsAloneTest = class(TTestCase)
  private
    FForm: TForm;
    FC, FD: TControl;
    FClass: TControlClass;  // of FC
    FSizesItself: Boolean;  // if it is a TTyLabel
    FAt: TPoint;            // where FC was put
    FAlign: TAlign;         // of FC, as it was designed
    FAnchors: TAnchors;     // with alNone, or if it has its own
    FOwnAnchors: Boolean;
    FShown: Boolean;
    FBeside: TAlign;        // of FD
    FSets: string;          // what the rows set, in that order
    FFirst: Integer;        // the row a list of one row has
    FSeen: array[0..4] of string;
    FStarts: array[0..4] of Integer;   // how wide FC is when the row is filled
    function NewList(ARows, AFirst: Integer): TTyControlList;
    procedure Fill(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure Note(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure CheckAll(const AWhat, ARow: string);
    procedure ShowTurned(Sender: TObject; AIndex: Integer; AControl: TControl;
      var AVisible: Boolean);
    procedure EnableTurned(Sender: TObject; AIndex: Integer; AControl: TControl;
      var AEnabled: Boolean);
    procedure BeforeAll(Sender: TObject; ACanvas: TCanvas; ARect: TRect);
    procedure FillAndFree(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    procedure FillOnce(Sender: TObject; ACanvas: TCanvas; Index: Integer; ARect: TRect;
      AState: TOwnerDrawState);
    { What a row looks like with both at the right, FD, which was there first, at the edge. }
    function BothAtTheRight(AList: TTyControlList): string;
    { And with FC where it was designed. }
    function Designed(AList: TTyControlList): string;
    procedure Size(AList: TTyControlList; AStep: Integer);
    { AScaled: the form was scaled and scaled back between the sizes. }
    procedure CheckRows(const ASets: string; AScaled: Boolean = False);
    { AHidden: designed so that it does not show. }
    procedure CheckEveryControl(const ASets: string; AHidden: Boolean = False);
  protected
    procedure SetUp; override;
    procedure TearDown; override;
  published
    procedure TestAGreatestWidthAndAnotherBound;
    procedure TestAGreatestHeightAndAnotherBound;
    procedure TestTheRowThatHasAGreatestSizeKeepsToIt;
    procedure TestAnotherAlign;
    procedure TestAnotherAlignAndAnotherBound;
    procedure TestAnotherAlignInOneRowOnly;
    procedure TestAnotherAlignThroughAScaledForm;
    procedure TestAnotherAlignGivesTheAskedWidth;
    procedure TestAStretchedControlStretchesAgain;
    procedure TestAnAlignIsOneRowsOnly;
    procedure TestAnAlignSetInAQuestionIsOneRowsOnly;
    procedure TestAnAlignSetBeforeTheRowsIsTheItems;
    procedure TestAnAlignSetOutsideTheRows;
    procedure TestAGreatestWidthIsOneRowsOnly;
    procedure TestAPlaceThatIsSetOnceStays;
    procedure TestAGreatestWidthSetOutsideTheRows;
    procedure TestAnAlignOutsideTheRowsIsAsOnAPanel;
    procedure TestAnchorsOutsideTheRowsAreAsOnAPanel;
    procedure TestAGreatestWidthAtRestIsScaled;
    procedure TestTheLimitsComeBackAsTheyWere;
    procedure TestANeighbourOrAnAutoSizeIsOneRowsOnly;
    procedure TestAControlThatARowFrees;
    procedure TestNeighboursKeepTheirOrder;
    procedure TestATurnThatABoundGivesStays;
    procedure TestAnchorsThatARowSetsAreItsOwn;
    procedure TestALabelOfTheLclKeepsItsWidth;
    procedure TestAnAlignedControlHeldAtTheFarSide;
    procedure TestALabelThatNeedsMoreIsNotMoved;
  end;

implementation

type
  THostForm = class(TForm)
  published
    CL: TTyControlList;
  end;

  { A form that makes its list wider before the list itself is told that it was loaded, as an
    aligned list can be. }
  TWideningForm = class(THostForm)
  protected
    procedure Loaded; override;
  end;

  { One that scales it then, as a frame does that is put on a form of another resolution while
    that form is being read. }
  TScalingForm = class(THostForm)
  protected
    procedure Loaded; override;
  end;

  TComponentAccess = class(TComponent);

{ TCLProbe }

procedure TCLProbe.Down(X, Y: Integer; AShift: TShiftState);
begin
  MouseDown(mbLeft, AShift, X, Y);
end;

procedure TCLProbe.Up(X, Y: Integer; AShift: TShiftState);
begin
  MouseUp(mbLeft, AShift, X, Y);
end;

procedure TCLProbe.ClickAt(X, Y: Integer; AShift: TShiftState);
begin
  Down(X, Y, AShift);
  Up(X, Y, AShift);
end;

procedure TCLProbe.Move(X, Y: Integer);
begin
  MouseMove([], X, Y);
end;

procedure TCLProbe.Leave;
begin
  MouseLeave;
end;

procedure TCLProbe.Key(AKey: Word; AShift: TShiftState);
begin
  KeyDown(AKey, AShift);
end;

procedure TCLProbe.Wheel(ADelta: Integer);
begin
  DoMouseWheel([], ADelta, Point(10, 10));
end;

function TCLProbe.Hint(X, Y: Integer; out ARect: TRect): string;
var
  info: THintInfo;
begin
  info := Default(THintInfo);
  info.HintControl := Self;
  info.CursorPos := Point(X, Y);
  info.HintStr := '';
  Perform(CM_HINTSHOW, 0, LParam(@info));
  ARect := info.CursorRect;
  Result := info.HintStr;
end;

function TCLProbe.ItemCentre(AIndex: Integer): TPoint;
var
  r: TRect;
begin
  r := ItemRect(AIndex);
  Result := Point((r.Left + r.Right) div 2, (r.Top + r.Bottom) div 2);
end;

function TCLProbe.Allowed(AClass: TClass): Boolean;
begin
  Result := ChildClassAllowed(AClass);
end;

function TCLProbe.DesignArea: TRect;
begin
  Result := Rect(0, 0, 0, 0);
  AdjustClientRect(Result);
end;

procedure TCLProbe.Focus;
begin
  DoEnter;
end;

function TCLProbe.BasePressed: Boolean;
begin
  Result := FPressed;
end;

procedure TCLProbe.LoseCapture;
begin
  { What a modal dialog opened from a handler does to the press: the capture goes elsewhere
    and the release never comes. }
  CaptureChanged;
end;

{ TControlListTest }

procedure TControlListTest.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 600, 500);
  FCtl := TTyStyleController.Create(nil);
  FCtl.ThemeName := 'default';
  FCtl.Mode := 'light';
  FLog := TStringList.Create;
  FDrawn := TStringList.Create;
  FClickIndex := -2;
  FClicks := 0;
end;

procedure TControlListTest.TearDown;
begin
  FreeAndNil(FForm);
  FreeAndNil(FCtl);
  FreeAndNil(FLog);
  FreeAndNil(FDrawn);
end;

function TControlListTest.NewList(AW, AH: Integer): TCLProbe;
begin
  Result := TCLProbe.Create(FForm);
  Result.Parent := FForm;
  Result.Controller := FCtl;
  Result.Font.PixelsPerInch := 96;
  Result.SetBounds(0, 0, AW, AH);
end;

function TControlListTest.Shot(AList: TTyCustomControlList): TBitmap;
begin
  Result := TBitmap.Create;
  Result.PixelFormat := pf24bit;
  Result.SetSize(AList.Width, AList.Height);
  Result.Canvas.Brush.Color := clFuchsia;
  Result.Canvas.FillRect(0, 0, AList.Width, AList.Height);
  AList.RenderTo(Result.Canvas);
end;

procedure TControlListTest.NoteBefore(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
begin
  FDrawn.Add(Format('%d:%d,%d,%d,%d', [Index, ARect.Left, ARect.Top, ARect.Right, ARect.Bottom]));
end;

procedure TControlListTest.NoteChange(Sender: TObject);
begin
  FLog.Add('change ' + IntToStr(TTyCustomControlList(Sender).ItemIndex));
end;

procedure TControlListTest.NoteItemClick(Sender: TObject);
begin
  FLog.Add('item ' + IntToStr(TTyCustomControlList(Sender).ItemIndex));
end;

procedure TControlListTest.NoteDblClick(Sender: TObject);
begin
  FLog.Add('dbl ' + IntToStr(TTyCustomControlList(Sender).ItemIndex));
end;

procedure TControlListTest.NoteButtonClick(Sender: TObject);
begin
  Inc(FClicks);
  FClickIndex := TTyCustomControlListButton(Sender).ControlList.ItemIndex;
end;

procedure TControlListTest.OddItemsOff(Sender: TObject; AIndex: Integer; var AEnabled: Boolean);
begin
  AEnabled := not Odd(AIndex);
end;

procedure TControlListTest.HideOnOdd(Sender: TObject; AIndex: Integer; AControl: TControl;
  var AVisible: Boolean);
begin
  if Odd(AIndex) then AVisible := False;
end;

procedure TControlListTest.DisableOnOdd(Sender: TObject; AIndex: Integer; AControl: TControl;
  var AEnabled: Boolean);
begin
  if Odd(AIndex) then AEnabled := False;
  FLog.Add(Format('%d:%s', [AIndex, BoolToStr(AControl.Enabled, 'on', 'off')]));
end;

procedure TControlListTest.CaptionPerRow(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
var
  c: TControl;
  i: Integer;
begin
  for i := 0 to TTyCustomControlList(Sender).ItemControls.ControlCount - 1 do
  begin
    c := TTyCustomControlList(Sender).ItemControls.Controls[i];
    if c is TTyLabel then
      TTyLabel(c).Caption := StringOfChar('W', 4 + Index * 6);
  end;
end;

procedure TControlListTest.ItemHint(Sender: TObject; AIndex: Integer; var AHint: string);
begin
  AHint := Format('item %d (%s)', [AIndex, AHint]);
end;

type
  TListButtonAccess = class(TTyControlListButton);

procedure TControlListTest.LoseOnItemClick(Sender: TObject);
begin
  FLog.Add('item ' + IntToStr(TTyCustomControlList(Sender).ItemIndex));
  TCLProbe(Sender).LoseCapture;
end;

procedure TControlListTest.NotePressed(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
begin
  if (FBtn <> nil) and (tysActive in TListButtonAccess(FBtn).CurrentStates) then
    FLog.Add('pressed ' + IntToStr(Index));
end;

function RedAt(ABmp: TBitmap; X, Y: Integer): Boolean;
var
  c: TColor;
begin
  c := ColorToRGB(ABmp.Canvas.Pixels[X, Y]);
  Result := (Red(c) > 200) and (Green(c) < 60) and (Blue(c) < 60);
end;

{ Pixels in R that are light (all channels > 220) or dark (all < 110). }
function CountShade(ABmp: TBitmap; const R: TRect; ALight: Boolean): Integer;
var
  x, y: Integer;
  c: TColor;
begin
  Result := 0;
  for y := R.Top to R.Bottom - 1 do
    for x := R.Left to R.Right - 1 do
    begin
      c := ColorToRGB(ABmp.Canvas.Pixels[x, y]);
      if ALight then
      begin
        if (Red(c) > 220) and (Green(c) > 220) and (Blue(c) > 220) then Inc(Result);
      end
      else if (Red(c) < 110) and (Green(c) < 110) and (Blue(c) < 110) then Inc(Result);
    end;
end;

function CountLime(ABmp: TBitmap; const R: TRect): Integer;
var
  x, y: Integer;
  c: TColor;
begin
  Result := 0;
  for y := R.Top to R.Bottom - 1 do
    for x := R.Left to R.Right - 1 do
    begin
      c := ColorToRGB(ABmp.Canvas.Pixels[x, y]);
      if (Green(c) > 200) and (Red(c) < 90) and (Blue(c) < 90) then Inc(Result);
    end;
end;

function SameRGB(A, B: TColor; ATol: Integer = 6): Boolean;
begin
  A := ColorToRGB(A);
  B := ColorToRGB(B);
  Result := (Abs(Red(A) - Red(B)) <= ATol) and (Abs(Green(A) - Green(B)) <= ATol) and
    (Abs(Blue(A) - Blue(B)) <= ATol);
end;

{ Red when a declared default stops being the constructor's value. }
procedure TControlListTest.TestDefaults;
var
  L: TCLProbe;
begin
  L := NewList;
  AssertEquals('ItemHeight', 70, L.ItemHeight);
  AssertEquals('ItemWidth', 0, L.ItemWidth);
  AssertEquals('ItemCount', 0, L.ItemCount);
  AssertEquals('ItemIndex', -1, L.ItemIndex);
  AssertTrue('ColumnLayout', L.ColumnLayout = cltSingle);
  AssertFalse('MultiSelect', L.MultiSelect);
  AssertTrue('MarkDisabledItem', L.MarkDisabledItem);
  AssertTrue('TabStop', L.TabStop);
  AssertTrue('labels take the item ink', L.ItemSelectionOptions.UseFontColorForLabels);
  AssertTrue('HotColor', L.ItemSelectionOptions.HotColor = clDefault);
  AssertEquals('SelectedColorAlpha', 255, L.ItemSelectionOptions.SelectedColorAlpha);
  AssertTrue('ItemColor', L.ItemColor = clDefault);
  AssertEquals('no hot item', -1, L.HotItemIndex);
  AssertTrue('the row cache is on', L.RowCache);
end;

{ Red when a row is placed by (index + 1) or the content origin ignores the padding. }
procedure TControlListTest.TestSingleColumnGeometry;
var
  L: TCLProbe;
  r0, r1, r9: TRect;
begin
  L := NewList(300, 200);
  L.ItemHeight := 40;
  L.ItemCount := 10;
  r0 := L.ItemRect(0);
  r1 := L.ItemRect(1);
  r9 := L.ItemRect(9);
  AssertEquals('one item tall', 40, r0.Bottom - r0.Top);
  AssertEquals('the next item right below', r0.Bottom, r1.Top);
  AssertEquals('the tenth', r0.Top + 9 * 40, r9.Top);
  AssertTrue('inside the padding', r0.Top >= 0);
  AssertTrue('as wide as the list (less padding and the bar)',
    (r0.Right - r0.Left > 250) and (r0.Right <= 300));
  AssertEquals('out of range is empty', 0, L.ItemRect(10).Right - L.ItemRect(10).Left);
end;

{ Red when a margin is not part of the cell (items touch) or is counted twice. }
procedure TControlListTest.TestMarginsSeparateTheItems;
var
  L: TCLProbe;
  r0, r1: TRect;
  plain: Integer;
begin
  L := NewList(300, 400);
  L.ItemHeight := 40;
  L.ItemCount := 10;
  plain := L.ItemRect(0).Right - L.ItemRect(0).Left;
  L.ItemMargins.Left := 6;
  L.ItemMargins.Top := 3;
  L.ItemMargins.Right := 4;
  L.ItemMargins.Bottom := 5;
  r0 := L.ItemRect(0);
  r1 := L.ItemRect(1);
  AssertEquals('item height without its margins', 40, r0.Bottom - r0.Top);
  AssertEquals('the gap is bottom + top', 5 + 3, r1.Top - r0.Bottom);
  AssertEquals('the full width less left and right', plain - 10, r0.Right - r0.Left);
end;

{ Red when the hit test drifts from the painted rectangle, or a margin answers an item. }
procedure TControlListTest.TestItemAtPosIsTheInverseOfItemRect;
var
  L: TCLProbe;
  i: Integer;
  p: TPoint;
  r: TRect;
begin
  L := NewList(400, 300);
  L.ItemWidth := 90;
  L.ItemHeight := 50;
  L.ColumnLayout := cltMultiTopToBottom;
  L.ItemMargins.Bottom := 6;
  L.ItemCount := 40;
  for i := 0 to 11 do
  begin
    p := L.ItemCentre(i);
    AssertEquals('centre of ' + IntToStr(i), i, L.ItemAtPos(p.X, p.Y));
  end;
  r := L.ItemRect(0);
  AssertEquals('the bottom margin is no item', -1, L.ItemAtPos(r.Left + 5, r.Bottom + 2));
  AssertEquals('outside the list', -1, L.ItemAtPos(-5, 5));
end;

{ Red when cltMultiTopToBottom does not fill a row before the next (or counts columns wrongly). }
procedure TControlListTest.TestMultiTopToBottomFillsRows;
var
  L: TCLProbe;
  r0, r1, rc: TRect;
  cols: Integer;
begin
  L := NewList(400, 300);
  L.ItemWidth := 90;
  L.ItemHeight := 50;
  L.ColumnLayout := cltMultiTopToBottom;
  L.ItemCount := 100;
  r0 := L.ItemRect(0);
  r1 := L.ItemRect(1);
  AssertEquals('item 1 beside item 0', r0.Top, r1.Top);
  AssertEquals('one item width on', r0.Left + 90, r1.Left);
  cols := 1;
  while L.ItemRect(cols).Top = r0.Top do Inc(cols);
  AssertTrue('several columns in 400 px of 90', (cols >= 3) and (cols <= 4));
  rc := L.ItemRect(cols);
  AssertEquals('the next row starts at the left', r0.Left, rc.Left);
  AssertEquals('one row down', r0.Top + 50, rc.Top);
end;

{ Red when cltMultiLeftToRight fills rows instead of columns, or scrolls vertically. }
procedure TControlListTest.TestMultiLeftToRightFillsColumnsAndScrollsSideways;
var
  L: TCLProbe;
  r0, r1: TRect;
  rows: Integer;
begin
  L := NewList(400, 220);
  L.ItemWidth := 90;
  L.ItemHeight := 50;
  L.ColumnLayout := cltMultiLeftToRight;
  L.ItemCount := 100;
  r0 := L.ItemRect(0);
  r1 := L.ItemRect(1);
  AssertEquals('item 1 below item 0', r0.Left, r1.Left);
  AssertEquals('one item down', r0.Top + 50, r1.Top);
  rows := 1;
  while L.ItemRect(rows).Left = r0.Left do Inc(rows);
  AssertTrue('several rows in 220 px of 50', (rows >= 3) and (rows <= 4));
  AssertEquals('the next column', r0.Left + 90, L.ItemRect(rows).Left);
  L.ScrollPos := 90;
  AssertEquals('scrolled one column sideways', r0.Left, L.ItemRect(rows).Left);
  AssertEquals('...not down', r0.Top, L.ItemRect(rows).Top);
end;

{ Red when a column layout is honoured with no ItemWidth (VCL: it is then one column). }
procedure TControlListTest.TestNoItemWidthMeansOneColumn;
var
  L: TCLProbe;
begin
  L := NewList(400, 300);
  L.ItemHeight := 50;
  L.ColumnLayout := cltMultiTopToBottom;
  L.ItemCount := 10;
  AssertEquals('item 1 is under item 0', L.ItemRect(0).Bottom, L.ItemRect(1).Top);
end;

{ Red when the scroll range ignores the count, the clamp, or overflows for a big list. }
procedure TControlListTest.TestScrollRangeOfAHundredThousandItems;
var
  L: TCLProbe;
  r: TRect;
begin
  L := NewList(300, 210);
  L.ItemHeight := 70;
  L.ItemCount := 100000;
  L.ScrollPos := High(Integer);
  AssertTrue('scrolled to the end', L.ScrollPos > 6900000);
  r := L.ItemRect(99999);
  AssertTrue('the last item is at the bottom of the view', (r.Bottom > 150) and (r.Bottom <= 210));
  L.ScrollPos := -50;
  AssertEquals('not before the start', 0, L.ScrollPos);
end;

{ Red when ItemIndex does not scroll its item into view, or OnChange fires on no change. }
procedure TControlListTest.TestItemIndexScrollsIntoViewAndFiresOnChange;
var
  L: TCLProbe;
  r: TRect;
begin
  L := NewList(300, 200);
  L.ItemHeight := 40;
  L.ItemCount := 1000;
  L.OnChange := @NoteChange;
  L.ItemIndex := 500;
  r := L.ItemRect(500);
  AssertTrue('in view', (r.Top >= 0) and (r.Bottom <= 200));
  AssertEquals('one change', 'change 500', Trim(FLog.Text));
  L.ItemIndex := 500;
  AssertEquals('the same index is no change', 1, FLog.Count);
  L.ItemIndex := 5000;
  AssertEquals('clamped to the last', 999, L.ItemIndex);
end;

{ Red when a smaller count leaves ItemIndex past the end or keeps stale selection bits. }
procedure TControlListTest.TestItemCountClampsItemIndexAndClearsSelection;
var
  L: TCLProbe;
begin
  L := NewList;
  L.MultiSelect := True;
  L.ItemCount := 50;
  L.SelectAll;
  L.ItemIndex := 40;
  L.ItemCount := 20;
  AssertEquals('clamped', 19, L.ItemIndex);
  AssertEquals('the selection is cleared; the clamped current item is selected', 1,
    L.SelectedCount);
  AssertTrue('19', L.Selected[19]);
  L.ItemCount := 0;
  AssertEquals('none', -1, L.ItemIndex);
end;

{ Red when an arrow, Home/End or a page key moves by the wrong amount. }
procedure TControlListTest.TestKeyboardInOneColumn;
var
  L: TCLProbe;
begin
  L := NewList(300, 200);   // 200 high, 40 per item: four whole items a page
  L.ItemHeight := 40;
  L.ItemCount := 100;
  L.Key(VK_DOWN);
  AssertEquals('the first key lands on the first item', 0, L.ItemIndex);
  L.Key(VK_DOWN);
  AssertEquals('down', 1, L.ItemIndex);
  L.Key(VK_UP);
  AssertEquals('up', 0, L.ItemIndex);
  L.Key(VK_NEXT);
  AssertTrue('a page down', (L.ItemIndex >= 3) and (L.ItemIndex <= 5));
  L.Key(VK_END);
  AssertEquals('end', 99, L.ItemIndex);
  L.Key(VK_PRIOR);
  AssertTrue('a page up', (L.ItemIndex >= 94) and (L.ItemIndex <= 96));
  L.Key(VK_HOME);
  AssertEquals('home', 0, L.ItemIndex);
  L.Key(VK_RIGHT);
  AssertEquals('right does nothing in one column', 0, L.ItemIndex);
end;

{ Red when up/down in a grid move by one item instead of one row (or left/right by a row). }
procedure TControlListTest.TestKeyboardInAGrid;
var
  L: TCLProbe;
  cols: Integer;
begin
  L := NewList(400, 300);
  L.ItemWidth := 90;
  L.ItemHeight := 50;
  L.ColumnLayout := cltMultiTopToBottom;
  L.ItemCount := 100;
  cols := 1;
  while L.ItemRect(cols).Top = L.ItemRect(0).Top do Inc(cols);
  L.ItemIndex := 0;
  L.Key(VK_RIGHT);
  AssertEquals('right', 1, L.ItemIndex);
  L.Key(VK_DOWN);
  AssertEquals('down a row', 1 + cols, L.ItemIndex);
  L.Key(VK_LEFT);
  AssertEquals('left', cols, L.ItemIndex);
  L.Key(VK_UP);
  AssertEquals('up a row', 0, L.ItemIndex);
end;

{ Red when the keyboard lands on an item OnEnableItem turned off. }
procedure TControlListTest.TestKeyboardSkipsDisabledItems;
var
  L: TCLProbe;
begin
  L := NewList;
  L.ItemHeight := 30;
  L.ItemCount := 10;
  L.OnEnableItem := @OddItemsOff;
  L.ItemIndex := 0;
  L.Key(VK_DOWN);
  AssertEquals('item 1 is off: on to 2', 2, L.ItemIndex);
  L.Key(VK_UP);
  AssertEquals('back over 1 to 0', 0, L.ItemIndex);
  L.Key(VK_END);
  AssertEquals('9 is off: the last one on', 8, L.ItemIndex);
end;

{ Red when a click does not select, does not report, or reports before ItemIndex moved. }
procedure TControlListTest.TestClickSelectsAndReportsTheItem;
var
  L: TCLProbe;
  p: TPoint;
begin
  L := NewList;
  L.ItemHeight := 40;
  L.ItemCount := 10;
  L.OnChange := @NoteChange;
  L.OnItemClick := @NoteItemClick;
  p := L.ItemCentre(2);
  L.ClickAt(p.X, p.Y);
  AssertEquals('selected', 2, L.ItemIndex);
  AssertEquals('change then item click', 'change 2|item 2',
    StringReplace(Trim(FLog.Text), LineEnding, '|', [rfReplaceAll]));
  FLog.Clear;
  L.ClickAt(p.X, p.Y);
  AssertEquals('a click on the current item: an item click, no change', 'item 2', Trim(FLog.Text));
  AssertTrue('selected', L.Selected[2]);
  AssertFalse('only it', L.Selected[1]);
end;

{ Red when Ctrl does not toggle or Shift does not take the range from the anchor. }
procedure TControlListTest.TestMultiSelectCtrlAndShift;
var
  L: TCLProbe;
  p: TPoint;
  i: Integer;
begin
  L := NewList(300, 400);
  L.ItemHeight := 30;
  L.ItemCount := 20;
  L.MultiSelect := True;
  p := L.ItemCentre(2);
  L.ClickAt(p.X, p.Y);
  p := L.ItemCentre(5);
  L.ClickAt(p.X, p.Y, [ssCtrl]);
  AssertEquals('two', 2, L.SelectedCount);
  AssertTrue('2', L.Selected[2]);
  AssertTrue('5', L.Selected[5]);
  AssertEquals('the current one', 5, L.ItemIndex);
  L.ClickAt(p.X, p.Y, [ssCtrl]);
  AssertFalse('Ctrl again takes it out', L.Selected[5]);
  AssertEquals('it stays current', 5, L.ItemIndex);
  p := L.ItemCentre(8);
  L.ClickAt(p.X, p.Y, [ssShift]);
  { The anchor is the last Ctrl click, 5: Shift selects 5..8 alone. }
  for i := 0 to 19 do
    AssertEquals('range ' + IntToStr(i), (i >= 5) and (i <= 8), L.Selected[i]);
  p := L.ItemCentre(1);
  L.ClickAt(p.X, p.Y);
  AssertEquals('a plain click leaves one', 1, L.SelectedCount);
end;

{ Red when Shift+arrow does not grow the range from where it started. }
procedure TControlListTest.TestShiftArrowExtendsFromTheAnchor;
var
  L: TCLProbe;
begin
  L := NewList(300, 400);
  L.ItemHeight := 30;
  L.ItemCount := 20;
  L.MultiSelect := True;
  L.ItemIndex := 3;
  L.Key(VK_DOWN, [ssShift]);
  L.Key(VK_DOWN, [ssShift]);
  AssertEquals('3..5', 3, L.SelectedCount);
  AssertTrue('3', L.Selected[3]);
  AssertTrue('5', L.Selected[5]);
  L.Key(VK_UP, [ssShift]);
  AssertEquals('back to 3..4', 2, L.SelectedCount);
  L.Key(VK_DOWN);
  AssertEquals('a plain arrow: one', 1, L.SelectedCount);
  AssertTrue('5', L.Selected[5]);
end;

{ Red when SelectAll counts bits past the last item, or Ctrl+A is ignored. }
procedure TControlListTest.TestSelectAllAndClearOnAHundredThousand;
var
  L: TCLProbe;
begin
  L := NewList;
  L.ItemCount := 100001;
  L.MultiSelect := True;
  L.Key(VK_A, [ssCtrl]);
  AssertEquals('all', 100001, L.SelectedCount);
  AssertTrue('the last', L.Selected[100000]);
  L.ClearSelection;
  AssertEquals('none', 0, L.SelectedCount);
  AssertEquals('no current item', -1, L.ItemIndex);
  L.MultiSelect := False;
  L.SelectAll;
  AssertEquals('single select: nothing', 0, L.SelectedCount);
end;

{ Red when a wheel notch does not scroll exactly one item (or pixels when smooth). }
procedure TControlListTest.TestWheelScrollsOneItemOrPixels;
var
  L: TCLProbe;
begin
  L := NewList(300, 200);
  L.ItemHeight := 40;
  L.ItemCount := 100;
  L.Wheel(-120);
  AssertEquals('one item', 40, L.ScrollPos);
  L.Wheel(120);
  AssertEquals('back', 0, L.ScrollPos);
  L.SmoothMouseWheelScrolling := True;
  L.Wheel(-120);
  AssertTrue('pixels, not an item', (L.ScrollPos > 0) and (L.ScrollPos <> 40));
end;

{ Red when the hot item does not follow the pointer or is not cleared on leave. }
procedure TControlListTest.TestHotItemFollowsThePointer;
var
  L: TCLProbe;
  p: TPoint;
begin
  L := NewList;
  L.ItemHeight := 40;
  L.ItemCount := 10;
  p := L.ItemCentre(3);
  L.Move(p.X, p.Y);
  AssertEquals('hot', 3, L.HotItemIndex);
  L.Wheel(-120);
  AssertEquals('scrolled under a still pointer', 4, L.HotItemIndex);
  L.Leave;
  AssertEquals('gone', -1, L.HotItemIndex);
end;

{ Red when a state is missing from what the row is drawn with. }
procedure TControlListTest.TestItemStates;
var
  L: TCLProbe;
  p: TPoint;
begin
  L := NewList;
  L.ItemHeight := 40;
  L.ItemCount := 10;
  L.OnEnableItem := @OddItemsOff;
  L.ItemIndex := 2;
  AssertTrue('selected', odSelected in L.GetItemState(2));
  AssertFalse('not focused', odFocused in L.GetItemState(2));
  AssertTrue('off', L.GetItemState(3) = [odDisabled]);
  p := L.ItemCentre(4);
  L.Move(p.X, p.Y);
  AssertTrue('hot', odHotLight in L.GetItemState(4));
  AssertTrue('nothing', L.GetItemState(6) = []);
end;

{ Red when OnBeforeDrawItem runs for items out of view, or ARect is not the item's own. }
procedure TControlListTest.TestBeforeDrawItemOnlyForVisibleItems;
var
  L: TCLProbe;
  bmp: TBitmap;
begin
  L := NewList(300, 200);
  L.ItemHeight := 50;
  L.ItemCount := 1000;
  L.OnBeforeDrawItem := @NoteBefore;
  L.ScrollPos := 50 * 100;
  bmp := Shot(L);
  bmp.Free;
  AssertTrue('a screenful, not a thousand', (FDrawn.Count >= 4) and (FDrawn.Count <= 6));
  AssertTrue('starting at 100: ' + FDrawn[0], Pos('100:', FDrawn[0]) = 1);
  AssertEquals('in the item''s own coordinates', '100:0,0,' +
    IntToStr(L.ItemRect(100).Right - L.ItemRect(100).Left) + ',50', FDrawn[0]);
end;

{ Red when the cache is not used (every row repainted) or is keyed so a scroll misses. }
procedure TControlListTest.TestRowCacheScrollRendersOnlyNewRows;
var
  L: TCLProbe;
  n0, n1, n2: Int64;
begin
  L := NewList(300, 200);
  L.ItemHeight := 50;
  L.ItemCount := 100000;
  Shot(L).Free;
  n0 := L.RenderedItemCount;
  AssertTrue('the first paint renders a screenful', (n0 >= 4) and (n0 <= 6));
  Shot(L).Free;
  AssertEquals('nothing changed: nothing rendered', n0, L.RenderedItemCount);
  L.ScrollPos := 50;
  Shot(L).Free;
  n1 := L.RenderedItemCount;
  AssertEquals('one item in: one rendered', n0 + 1, n1);
  L.ScrollPos := 75;
  Shot(L).Free;
  n2 := L.RenderedItemCount;
  AssertTrue('half an item: at most one', n2 - n1 <= 1);
  L.RowCache := False;
  Shot(L).Free;
  AssertTrue('without the cache every row again', L.RenderedItemCount - n2 >= 4);
end;

{ #806. Red when a row's picture is resized in place: the LCL takes the old one over into the new
  size pixel by pixel, to be painted over right after. Held against the same list without kept
  pictures, which paints the same rows. }
procedure TControlListTest.TestAWiderRowCostsNoCopyOfTheOldOne;

  function Widen(ACache: Boolean): QWord;
  var
    L: TCLProbe;
    i: Integer;
  begin
    L := NewList(700, 500);
    L.ItemHeight := 50;
    L.ItemCount := 100;
    L.RowCache := ACache;
    Shot(L).Free;
    Result := GetTickCount64;
    for i := 1 to 12 do
    begin
      L.Width := 700 + i * 8;
      Shot(L).Free;
    end;
    Result := GetTickCount64 - Result;
    L.Visible := False;
  end;

var
  kept, plain, t: QWord;
  i: Integer;
begin
  { the best of three, for a machine that does something else at the same time }
  kept := High(QWord);
  plain := High(QWord);
  for i := 1 to 3 do
  begin
    t := Widen(False);
    if t < plain then plain := t;
    t := Widen(True);
    if t < kept then kept := t;
  end;
  AssertTrue(Format('twelve steps wider: %d ms with the row cache, %d without', [kept, plain]),
    kept <= 3 * plain + 60);
end;

{ Red when a hover repaints every row (or none: the hot look would stay stale). }
procedure TControlListTest.TestRowCacheHoverRendersTwoRows;
var
  L: TCLProbe;
  n0: Int64;
  p: TPoint;
begin
  L := NewList(300, 200);
  L.ItemHeight := 50;
  L.ItemCount := 100;
  p := L.ItemCentre(1);
  L.Move(p.X, p.Y);
  Shot(L).Free;
  n0 := L.RenderedItemCount;
  p := L.ItemCentre(2);
  L.Move(p.X, p.Y);
  Shot(L).Free;
  AssertEquals('the item it left and the one it entered', n0 + 2, L.RenderedItemCount);
end;

{ Red when Invalidate keeps stale rows or UpdateItem drops more (or less) than its own. }
procedure TControlListTest.TestInvalidateAndUpdateItemDropTheirRows;
var
  L: TCLProbe;
  n0: Int64;
begin
  L := NewList(300, 200);
  L.ItemHeight := 50;
  L.ItemCount := 100;
  Shot(L).Free;
  n0 := L.RenderedItemCount;
  L.UpdateItem(1);
  Shot(L).Free;
  AssertEquals('one row again', n0 + 1, L.RenderedItemCount);
  n0 := L.RenderedItemCount;
  L.Invalidate;
  Shot(L).Free;
  AssertTrue('every row again', L.RenderedItemCount - n0 >= 4);
end;

{ Red when the template's controls are not painted into each row (or at the template's place
  instead of the row's). }
procedure TControlListTest.TestTemplateControlPaintedInEveryRow;
var
  L: TCLProbe;
  bmp: TBitmap;
  r0, r2: TRect;
begin
  L := NewList(300, 300);
  L.ItemHeight := 50;
  L.ItemCount := 10;
  FShape := TShape.Create(FForm);
  FShape.Brush.Color := clRed;
  FShape.Pen.Color := clRed;
  FShape.SetBounds(10, 10, 20, 20);
  L.AddControlToItem(FShape);
  AssertTrue('in the template', FShape.Parent = L.ItemControls);
  AssertFalse('not on the list', FShape.Parent = L);
  bmp := Shot(L);
  try
    r0 := L.ItemRect(0);
    r2 := L.ItemRect(2);
    AssertTrue('row 0', RedAt(bmp, r0.Left + 20, r0.Top + 20));
    AssertTrue('row 2', RedAt(bmp, r2.Left + 20, r2.Top + 20));
    AssertFalse('not between', RedAt(bmp, r0.Left + 20, r0.Top + 40));
    AssertFalse('not right of it', RedAt(bmp, r0.Left + 40, r0.Top + 20));
  finally
    bmp.Free;
  end;
end;

{ Red when OnShowControl is ignored when painting or when hit-testing. }
procedure TControlListTest.TestOnShowControlHidesPerItem;
var
  L: TCLProbe;
  bmp: TBitmap;
  r0, r1: TRect;
begin
  L := NewList(300, 300);
  L.ItemHeight := 50;
  L.ItemCount := 10;
  FShape := TShape.Create(FForm);
  FShape.Brush.Color := clRed;
  FShape.Pen.Color := clRed;
  FShape.SetBounds(10, 10, 20, 20);
  L.AddControlToItem(FShape);
  L.OnShowControl := @HideOnOdd;
  bmp := Shot(L);
  try
    r0 := L.ItemRect(0);
    r1 := L.ItemRect(1);
    AssertTrue('shown in 0', RedAt(bmp, r0.Left + 20, r0.Top + 20));
    AssertFalse('hidden in 1', RedAt(bmp, r1.Left + 20, r1.Top + 20));
  finally
    bmp.Free;
  end;
  AssertTrue('the template keeps its own Visible', FShape.Visible);
  AssertTrue('hit in 0', L.ItemControlAtPos(0, r0.Left + 20, r0.Top + 20) = FShape);
  AssertNull('nothing to hit in 1', L.ItemControlAtPos(1, r1.Left + 20, r1.Top + 20));
end;

{ Red when the control is not disabled while an item asks it, or stays disabled after. }
procedure TControlListTest.TestOnEnableControlIsPerItemAndRestored;
var
  L: TCLProbe;
  lbl: TTyLabel;
begin
  L := NewList(300, 150);
  L.ItemHeight := 50;
  L.ItemCount := 3;
  lbl := TTyLabel.Create(FForm);
  lbl.Caption := 'x';
  lbl.SetBounds(5, 5, 40, 20);
  L.AddControlToItem(lbl);
  L.OnEnableControl := @DisableOnOdd;
  Shot(L).Free;
  AssertTrue('asked for every item painted', FLog.Count >= 3);
  AssertTrue('enabled again after the paint', lbl.Enabled);
  AssertNull('a disabled control takes no click in that item',
    L.ItemControlAtPos(1, L.ItemRect(1).Left + 10, L.ItemRect(1).Top + 10));
  AssertTrue('but in the next', L.ItemControlAtPos(2, L.ItemRect(2).Left + 10,
    L.ItemRect(2).Top + 10) = lbl);
end;

{ Red when the selected item is not filled with the theme's selection, or a label keeps its
  resting ink on it. }
procedure TControlListTest.TestSelectedItemIsFilledAndLabelTakesItsInk;
var
  L: TCLProbe;
  bmp: TBitmap;
  r0, r1: TRect;
  sel, rest: TColor;
  lbl: TTyLabel;
begin
  L := NewList(300, 200);
  L.ItemHeight := 50;
  L.ItemCount := 5;
  lbl := TTyLabel.Create(FForm);
  lbl.Controller := FCtl;
  lbl.Caption := 'abc';
  lbl.SetBounds(60, 10, 80, 30);
  L.AddControlToItem(lbl);
  L.ItemIndex := 1;
  AssertTrue('the label was not set by anyone', lbl.Font.Color = clDefault);
  bmp := Shot(L);
  try
    r0 := L.ItemRect(0);
    r1 := L.ItemRect(1);
    rest := bmp.Canvas.Pixels[r0.Left + 30, r0.Top + 40];
    sel := bmp.Canvas.Pixels[r1.Left + 30, r1.Top + 40];
    AssertFalse('the selected item has its own fill', SameRGB(rest, sel, 30));
    { The default theme's selection is the accent, a blue. }
    AssertTrue('the accent', Blue(ColorToRGB(sel)) > Red(ColorToRGB(sel)) + 60);
    { The text itself, where the label is (x 60-140, y 10-40): the light theme's resting ink is
      dark, the ink on the accent is white. }
    AssertTrue('text at rest is dark',
      CountShade(bmp, Rect(r0.Left + 60, r0.Top + 10, r0.Left + 140, r0.Top + 40), False) > 5);
    AssertTrue('text on the selection is light',
      CountShade(bmp, Rect(r1.Left + 60, r1.Top + 10, r1.Left + 140, r1.Top + 40), True) > 5);
    AssertEquals('no resting ink on the selection', 0,
      CountShade(bmp, Rect(r1.Left + 60, r1.Top + 10, r1.Left + 140, r1.Top + 40), False));
  finally
    bmp.Free;
  end;
  AssertTrue('the label''s own colour is back', lbl.Font.Color = clDefault);
end;

function StreamText(AComp: TComponent): string;
var
  bin, txt: TMemoryStream;
begin
  bin := TMemoryStream.Create;
  txt := TMemoryStream.Create;
  try
    bin.WriteComponent(AComp);
    bin.Position := 0;
    ObjectBinaryToText(bin, txt);
    SetLength(Result, txt.Size);
    if txt.Size > 0 then Move(txt.Memory^, Result[1], txt.Size);
  finally
    bin.Free;
    txt.Free;
  end;
end;

type
  TParentFontAccess = class(TControl);

{ #530. Red when painting a selected, hot or disabled row leaves a property of the template's
  labels changed: ParentFont cleared (the list's font no longer reaches them) or anything else
  a form file would carry. }
procedure TControlListTest.TestPaintingLeavesTheTemplateUnchanged;
var
  L: TCLProbe;
  tl: TTyLabel;
  ll: TLabel;
  before1, before2: string;
  p: TPoint;
  bmp: TBitmap;
  r: TRect;
begin
  L := NewList(300, 300);
  L.ItemHeight := 50;
  L.ItemCount := 5;
  L.Font.Size := 20;
  tl := TTyLabel.Create(FForm);
  tl.Name := 'TL';
  tl.Controller := FCtl;
  tl.Caption := 'WWWW';
  tl.SetBounds(60, 5, 100, 40);
  L.AddControlToItem(tl);
  ll := TLabel.Create(FForm);
  ll.Name := 'LL';
  ll.Caption := 'WWWW';
  ll.AutoSize := False;
  ll.SetBounds(170, 5, 100, 40);
  L.AddControlToItem(ll);
  L.ItemSelectionOptions.SelectedFontColor := clLime;
  L.ItemSelectionOptions.HotFontColor := clLime;
  AssertTrue('TTyLabel takes the list font', TParentFontAccess(tl).ParentFont);
  AssertTrue('TLabel takes the list font', TParentFontAccess(ll).ParentFont);
  before1 := StreamText(tl);
  before2 := StreamText(ll);
  L.OnEnableItem := @OddItemsOff;
  L.ItemIndex := 2;
  p := L.ItemCentre(0);
  L.Move(p.X, p.Y);
  bmp := Shot(L);
  try
    r := L.ItemRect(2);
    { The ink really is the item's: lime text in the selected row, in both kinds of label. }
    AssertTrue('TTyLabel in the selected ink', CountLime(bmp, Rect(r.Left + 60, r.Top + 5,
      r.Left + 160, r.Top + 45)) > 5);
    AssertTrue('TLabel in the selected ink', CountLime(bmp, Rect(r.Left + 170, r.Top + 5,
      r.Left + 270, r.Top + 45)) > 5);
    r := L.ItemRect(4);
    AssertEquals('a resting row keeps its ink', 0, CountLime(bmp, Rect(r.Left + 60, r.Top + 5,
      r.Left + 270, r.Top + 45)));
  finally
    bmp.Free;
  end;
  AssertTrue('TTyLabel still takes the list font', TParentFontAccess(tl).ParentFont);
  AssertTrue('TLabel still takes the list font', TParentFontAccess(ll).ParentFont);
  AssertEquals('TTyLabel streams the same', before1, StreamText(tl));
  AssertEquals('TLabel streams the same', before2, StreamText(ll));
  L.Font.Size := 8;
  AssertEquals('the list font reaches the TTyLabel', 8, tl.Font.Size);
  AssertEquals('the list font reaches the TLabel', 8, ll.Font.Size);
end;

procedure TControlListTest.TestRvDesktopFontLabel;
var
  L: TCLProbe;
  ll: TLabel;
  tl: TTyLabel;
  s1, s2, a1, a2: string;
begin
  L := NewList(300, 300);
  L.ItemHeight := 50;
  L.ItemCount := 5;
  ll := TLabel.Create(FForm);
  ll.Name := 'LL';
  ll.Caption := 'WWWW';
  ll.AutoSize := False;
  ll.SetBounds(170, 5, 100, 40);
  L.AddControlToItem(ll);
  tl := TTyLabel.Create(FForm);
  tl.Name := 'TL';
  tl.Controller := FCtl;
  tl.Caption := 'WWWW';
  tl.SetBounds(60, 5, 100, 40);
  L.AddControlToItem(tl);
  L.ItemSelectionOptions.SelectedFontColor := clLime;
  s1 := Format('TLabel PF=%s DF=%s name=%s size=%d h=%d | TTyLabel PF=%s DF=%s name=%s size=%d',
    [BoolToStr(TParentFontAccess(ll).ParentFont, True), BoolToStr(TParentFontAccess(ll).DesktopFont, True),
     ll.Font.Name, ll.Font.Size, ll.Font.Height,
     BoolToStr(TParentFontAccess(tl).ParentFont, True), BoolToStr(TParentFontAccess(tl).DesktopFont, True),
     tl.Font.Name, tl.Font.Size]);
  a1 := StreamText(ll) + StreamText(tl);
  L.ItemIndex := 0;
  Shot(L).Free;
  s2 := Format('TLabel PF=%s DF=%s name=%s size=%d h=%d | TTyLabel PF=%s DF=%s name=%s size=%d',
    [BoolToStr(TParentFontAccess(ll).ParentFont, True), BoolToStr(TParentFontAccess(ll).DesktopFont, True),
     ll.Font.Name, ll.Font.Size, ll.Font.Height,
     BoolToStr(TParentFontAccess(tl).ParentFont, True), BoolToStr(TParentFontAccess(tl).DesktopFont, True),
     tl.Font.Name, tl.Font.Size]);
  a2 := StreamText(ll) + StreamText(tl);
  AssertEquals('flags/font after a selected paint', s1, s2);
  AssertEquals('stream', a1, a2);
end;

{ #530. Red when a label painted in a row's ink is left deaf afterwards: its font no longer
  tells it of a change (OnChange not hooked back), its parent's font no longer reaches it
  (WindowProc not given back), or the paint moved or resized an AutoSize label. The list keeps
  the default font, as most lists do. }
procedure TControlListTest.TestPaintedLabelsStillHearTheirFonts;
var
  L: TCLProbe;
  ll: TLabel;
  tl: TTyLabel;
  rl, rt: TRect;
begin
  L := NewList(300, 300);
  L.ItemHeight := 50;
  L.ItemCount := 5;
  ll := TLabel.Create(FForm);
  ll.Caption := 'WWWW';
  ll.AutoSize := True;
  ll.SetBounds(170, 5, 100, 40);
  L.AddControlToItem(ll);
  tl := TTyLabel.Create(FForm);
  tl.Controller := FCtl;
  tl.Caption := 'WWWW';
  tl.AutoSize := True;
  tl.SetBounds(60, 5, 100, 40);
  L.AddControlToItem(tl);
  L.ItemSelectionOptions.SelectedFontColor := clLime;
  L.ItemSelectionOptions.HotFontColor := clLime;
  L.ItemIndex := 0;
  L.Move(L.ItemCentre(2).X, L.ItemCentre(2).Y);
  Shot(L).Free;   // lays the AutoSize labels out
  rl := ll.BoundsRect;
  rt := tl.BoundsRect;
  Shot(L).Free;
  AssertTrue('the TLabel kept its bounds', ll.BoundsRect = rl);
  AssertTrue('the TTyLabel kept its bounds', tl.BoundsRect = rt);
  L.Font.Size := 11;
  AssertEquals('the list font still reaches the TLabel', 11, ll.Font.Size);
  AssertEquals('the list font still reaches the TTyLabel', 11, tl.Font.Size);
  AssertTrue('TLabel still takes the list font', TParentFontAccess(ll).ParentFont);
  ll.Font.Color := clRed;
  AssertFalse('the TLabel hears its own font again', TParentFontAccess(ll).ParentFont);
  tl.Font.Color := clRed;
  AssertFalse('the TTyLabel hears its own font again', TParentFontAccess(tl).ParentFont);
end;

{ Red when a SelectionOptions colour is not written to / read from its token, or not drawn. }
procedure TControlListTest.TestSelectionColorsAreTokenViews;
var
  L: TCLProbe;
  bmp: TBitmap;
  r: TRect;
begin
  L := NewList(300, 200);
  L.ItemHeight := 50;
  L.ItemCount := 5;
  L.ItemSelectionOptions.SelectedColor := clRed;
  AssertTrue('in the override', Pos('--controllist-selected-color: #FF0000', L.StyleOverride) > 0);
  AssertTrue('read back', L.ItemSelectionOptions.SelectedColor = clRed);
  L.ItemIndex := 2;
  bmp := Shot(L);
  try
    r := L.ItemRect(2);
    AssertTrue('drawn red', RedAt(bmp, r.Left + 5, r.Top + 25));
  finally
    bmp.Free;
  end;
  L.ItemSelectionOptions.SelectedColorAlpha := 128;
  AssertEquals('alpha read back', 128, L.ItemSelectionOptions.SelectedColorAlpha);
  bmp := Shot(L);
  try
    r := L.ItemRect(2);
    AssertFalse('faded: no longer full red', RedAt(bmp, r.Left + 5, r.Top + 25) and
      (Green(ColorToRGB(bmp.Canvas.Pixels[r.Left + 5, r.Top + 25])) < 20));
  finally
    bmp.Free;
  end;
  L.ItemSelectionOptions.SelectedColor := clDefault;
  L.ItemSelectionOptions.SelectedColorAlpha := 255;
  AssertEquals('taken out again', '', Trim(L.StyleOverride));
  L.ItemSelectionOptions.HotFontColor := clLime;
  AssertTrue('ink token', Pos('--controllist-hot-ink: #00FF00', L.StyleOverride) > 0);
end;

{ Red when ItemColor is not the at-rest fill. }
procedure TControlListTest.TestItemColorIsATokenView;
var
  L: TCLProbe;
  bmp: TBitmap;
  r: TRect;
begin
  L := NewList(300, 200);
  L.ItemHeight := 50;
  L.ItemCount := 5;
  L.ItemColor := clRed;
  AssertTrue('in the override', Pos('--controllist-item-color: #FF0000', L.StyleOverride) > 0);
  bmp := Shot(L);
  try
    r := L.ItemRect(3);
    AssertTrue('an item at rest is red', RedAt(bmp, r.Left + 5, r.Top + 25));
  finally
    bmp.Free;
  end;
  L.ItemColor := clDefault;
  AssertEquals('out', '', Trim(L.StyleOverride));
end;

{ Red when MarkDisabledItem has no effect (a turned-off item looks like the others). }
procedure TControlListTest.TestDisabledItemIsFaded;
var
  L: TCLProbe;
  bmp: TBitmap;
  r0, r1: TRect;
  on0, off1: TColor;
begin
  L := NewList(300, 300);
  L.ItemHeight := 50;
  L.ItemCount := 5;
  FShape := TShape.Create(FForm);
  FShape.Brush.Color := clRed;
  FShape.Pen.Color := clRed;
  FShape.SetBounds(10, 10, 20, 20);
  L.AddControlToItem(FShape);
  L.OnEnableItem := @OddItemsOff;
  bmp := Shot(L);
  try
    r0 := L.ItemRect(0);
    r1 := L.ItemRect(1);
    on0 := bmp.Canvas.Pixels[r0.Left + 20, r0.Top + 20];
    off1 := bmp.Canvas.Pixels[r1.Left + 20, r1.Top + 20];
    AssertTrue('on: red', RedAt(bmp, r0.Left + 20, r0.Top + 20));
    AssertFalse('off: faded', SameRGB(on0, off1, 20));
  finally
    bmp.Free;
  end;
  L.MarkDisabledItem := False;
  bmp := Shot(L);
  try
    AssertTrue('not marked: red', RedAt(bmp, r1.Left + 20, r1.Top + 20));
  finally
    bmp.Free;
  end;
end;

{ Red when the button's OnClick does not run, runs twice, or runs before ItemIndex is its row. }
procedure TControlListTest.TestButtonClickReportsItsRow;
var
  L: TCLProbe;
  b: TTyControlListButton;
  r: TRect;
begin
  L := NewList(300, 300);
  L.ItemHeight := 50;
  L.ItemCount := 10;
  b := TTyControlListButton.Create(FForm);
  b.Caption := 'Go';
  b.SetBounds(200, 10, 60, 30);
  b.OnClick := @NoteButtonClick;
  L.AddControlToItem(b);
  AssertTrue('the button knows its list', b.ControlList = L);
  r := L.ItemRect(3);
  L.OnItemClick := @NoteItemClick;
  L.ClickAt(r.Left + 230, r.Top + 25);
  AssertEquals('one click', 1, FClicks);
  AssertEquals('in row 3', 3, FClickIndex);
  AssertEquals('the row was selected first', 'item 3', Trim(FLog.Text));
  r := L.ItemRect(5);
  L.ClickAt(r.Left + 230, r.Top + 25);
  AssertEquals('and row 5', 5, FClickIndex);
  L.ClickAt(r.Left + 20, r.Top + 25);
  AssertEquals('beside the button: no button click', 2, FClicks);
end;

{ #538. Red when OnItemClick opens a modal window (the capture goes to it, the release never
  comes back) and the row's button is pressed all the same, or stays pressed. }
procedure TControlListTest.TestLostCaptureLeavesNoButtonPressed;
var
  L: TCLProbe;
  b: TTyControlListButton;
  r: TRect;
begin
  L := NewList(300, 300);
  L.ItemHeight := 50;
  L.ItemCount := 10;
  b := TTyControlListButton.Create(FForm);
  b.Caption := 'Go';
  b.SetBounds(200, 10, 60, 30);
  b.OnClick := @NoteButtonClick;
  L.AddControlToItem(b);
  FBtn := b;
  L.OnBeforeDrawItem := @NotePressed;
  r := L.ItemRect(2);
  L.Move(r.Left + 230, r.Top + 25);
  { The control: a press without a handler is pressed until the release. }
  L.Down(r.Left + 230, r.Top + 25);
  Shot(L).Free;
  AssertEquals('pressed while held', 'pressed 2', Trim(FLog.Text));
  L.Up(r.Left + 230, r.Top + 25);
  AssertEquals('a click', 1, FClicks);
  FLog.Clear;
  L.OnItemClick := @LoseOnItemClick;
  L.Down(r.Left + 230, r.Top + 25);
  Shot(L).Free;
  AssertEquals('the window took the press: nothing pressed', 'item 2', Trim(FLog.Text));
  AssertFalse('nor the list itself', L.BasePressed);
  L.Up(r.Left + 230, r.Top + 25);
  AssertEquals('and a stray release clicks nothing', 1, FClicks);
end;

{ Red when a release away from the pressed control (or on another row) still clicks it. }
procedure TControlListTest.TestReleaseElsewhereClicksNothing;
var
  L: TCLProbe;
  b: TTyControlListButton;
  r3, r4: TRect;
begin
  L := NewList(300, 300);
  L.ItemHeight := 50;
  L.ItemCount := 10;
  b := TTyControlListButton.Create(FForm);
  b.SetBounds(200, 10, 60, 30);
  b.OnClick := @NoteButtonClick;
  L.AddControlToItem(b);
  r3 := L.ItemRect(3);
  r4 := L.ItemRect(4);
  L.Down(r3.Left + 230, r3.Top + 25);
  L.Up(r4.Left + 230, r4.Top + 25);
  AssertEquals('the same button of another row is not the pressed one', 0, FClicks);
  L.Down(r3.Left + 230, r3.Top + 25);
  L.Up(r3.Left + 100, r3.Top + 25);
  AssertEquals('released beside it', 0, FClicks);
end;

procedure TControlListTest.TestLeaveRestoresListCursor;
var
  L: TCLProbe;
  b: TTyControlListButton;
  r: TRect;
begin
  L := NewList;
  L.ItemCount := 3;
  L.Cursor := crCross;
  b := TTyControlListButton.Create(FForm);
  b.Cursor := crHandPoint;
  b.SetBounds(200, 10, 60, 30);
  L.AddControlToItem(b);
  r := L.ItemRect(0);
  L.Move(r.Left + 230, r.Top + 25);
  AssertEquals('button cursor', crHandPoint, L.Cursor);
  L.Leave;
  AssertEquals('the list gets its own cursor back', crCross, L.Cursor);
end;

procedure TControlListTest.TestPressCancelledWhenRowChanges;
var
  L: TCLProbe;
  b: TTyControlListButton;
  r: TRect;
begin
  L := NewList(300, 300);
  L.ItemHeight := 50;
  L.ItemCount := 4;
  b := TTyControlListButton.Create(FForm);
  b.SetBounds(200, 10, 60, 30);
  b.OnClick := @NoteButtonClick;
  L.AddControlToItem(b);
  r := L.ItemRect(1);
  L.Down(r.Left + 230, r.Top + 25);
  L.ItemIndex := 2;
  L.Up(r.Left + 230, r.Top + 25);
  AssertEquals('no command on the wrong record', 0, FClicks);
  AssertEquals('the application selected row 2', 2, L.ItemIndex);
end;

procedure TControlListTest.TestReleaseRechecksRowEnabled;
var
  L: TCLProbe;
  b: TTyControlListButton;
  r: TRect;
begin
  L := NewList(300, 300);
  L.ItemHeight := 50;
  L.ItemCount := 4;
  b := TTyControlListButton.Create(FForm);
  b.SetBounds(200, 10, 60, 30);
  b.OnClick := @NoteButtonClick;
  L.AddControlToItem(b);
  r := L.ItemRect(1);
  L.Down(r.Left + 230, r.Top + 25);
  L.OnEnableItem := @OddItemsOff;
  L.Up(r.Left + 230, r.Top + 25);
  AssertEquals('the record was disabled during the press', 0, FClicks);
end;

{ Red when a turned-off item can be selected or its controls clicked. }
procedure TControlListTest.TestADisabledItemTakesNoClick;
var
  L: TCLProbe;
  b: TTyControlListButton;
  r: TRect;
begin
  L := NewList(300, 300);
  L.ItemHeight := 50;
  L.ItemCount := 10;
  L.OnEnableItem := @OddItemsOff;
  b := TTyControlListButton.Create(FForm);
  b.SetBounds(200, 10, 60, 30);
  b.OnClick := @NoteButtonClick;
  L.AddControlToItem(b);
  r := L.ItemRect(1);
  L.ClickAt(r.Left + 230, r.Top + 25);
  AssertEquals('no click', 0, FClicks);
  AssertEquals('not selected', -1, L.ItemIndex);
end;

{ Red when a double click is not reported, or is reported over a button. }
procedure TControlListTest.TestDoubleClickOnAnItem;
var
  L: TCLProbe;
  b: TTyControlListButton;
  r: TRect;
begin
  L := NewList(300, 300);
  L.ItemHeight := 50;
  L.ItemCount := 10;
  b := TTyControlListButton.Create(FForm);
  b.SetBounds(200, 10, 60, 30);
  L.AddControlToItem(b);
  L.OnItemDblClick := @NoteDblClick;
  r := L.ItemRect(2);
  L.ClickAt(r.Left + 20, r.Top + 25);
  L.ClickAt(r.Left + 20, r.Top + 25, [ssDouble]);
  AssertEquals('one', 'dbl 2', Trim(FLog.Text));
  L.ClickAt(r.Left + 230, r.Top + 25, [ssDouble]);
  AssertEquals('not over the button', 1, FLog.Count);
end;

{ Red when the button is drawn hot in every row, or in none. }
procedure TControlListTest.TestButtonLooksHotOnlyInTheHotRow;
var
  L: TCLProbe;
  b: TTyControlListButton;
  bmp: TBitmap;
  r1, r2, r3: TRect;
  c1, c2, c3: TColor;
begin
  L := NewList(300, 300);
  L.ItemHeight := 50;
  L.ItemCount := 10;
  b := TTyControlListButton.Create(FForm);
  b.Controller := FCtl;
  b.SetBounds(200, 10, 60, 30);
  L.AddControlToItem(b);
  r1 := L.ItemRect(1);
  r2 := L.ItemRect(2);
  r3 := L.ItemRect(3);
  L.Move(r2.Left + 230, r2.Top + 25);
  AssertEquals('hot row', 2, L.HotItemIndex);
  bmp := Shot(L);
  try
    { Sample the button face clear of its caption and border. }
    c1 := bmp.Canvas.Pixels[r1.Left + 205, r1.Top + 33];
    c2 := bmp.Canvas.Pixels[r2.Left + 205, r2.Top + 33];
    c3 := bmp.Canvas.Pixels[r3.Left + 205, r3.Top + 33];
    AssertTrue('the other rows alike', SameRGB(c1, c3, 2));
    AssertFalse('the hot row''s button is lit', SameRGB(c1, c2, 2));
  finally
    bmp.Free;
  end;
end;

{ Red when the hint does not name the item, or keeps one rectangle for every item. }
procedure TControlListTest.TestHintPerItemAndControl;
var
  L: TCLProbe;
  b: TTyControlListButton;
  r, hr: TRect;
  s: string;
begin
  L := NewList(300, 300);
  L.ItemHeight := 50;
  L.ItemCount := 10;
  b := TTyControlListButton.Create(FForm);
  b.SetBounds(200, 10, 60, 30);
  b.Hint := 'open';
  L.AddControlToItem(b);
  L.OnGetItemHint := @ItemHint;
  r := L.ItemRect(4);
  s := L.Hint(r.Left + 20, r.Top + 25, hr);
  AssertEquals('the item', 'item 4 ()', s);
  AssertTrue('asked again off this item', EqualRect(hr, r));
  s := L.Hint(r.Left + 230, r.Top + 25, hr);
  AssertEquals('the button''s hint in that item', 'item 4 (open)', s);
  AssertEquals('the button''s rectangle', r.Left + 200, hr.Left);
end;

{ Red when the template is not sized to the item (an anchored control does not follow). }
procedure TControlListTest.TestTemplateFollowsTheItemWidth;
var
  L: TCLProbe;
  s: TShape;
  w1, w2: Integer;
begin
  L := NewList(300, 200);
  L.ItemHeight := 50;
  L.ItemCount := 10;
  s := TShape.Create(FForm);
  s.Align := alRight;
  s.Width := 30;
  L.AddControlToItem(s);
  Shot(L).Free;
  w1 := L.ItemControls.Width;
  AssertEquals('the template is one item wide', L.ItemRect(0).Right - L.ItemRect(0).Left, w1);
  AssertEquals('an alRight control at its right', w1, s.Left + s.Width);
  L.Width := 400;
  Shot(L).Free;
  w2 := L.ItemControls.Width;
  AssertEquals('wider by the list''s growth', w1 + 100, w2);
  AssertEquals('and the control followed', w2, s.Left + s.Width);
end;

{ Red when an auto-sized TTyLabel in the template keeps its first width (layout never runs). }
procedure TControlListTest.TestAutoSizedLabelFollowsItsCaption;
var
  L: TCLProbe;
  lbl: TTyLabel;
  w0: Integer;
begin
  L := NewList(400, 200);
  L.ItemHeight := 50;
  L.ItemCount := 3;
  lbl := TTyLabel.Create(FForm);
  lbl.AutoSize := True;
  lbl.Caption := 'W';
  L.AddControlToItem(lbl);
  w0 := lbl.Width;
  L.OnBeforeDrawItem := @CaptionPerRow;
  Shot(L).Free;   // the last row painted has the longest caption
  AssertTrue('the label grew with its caption', lbl.Width > w0 + 20);
end;

{ Red when a windowed control may be dropped on the list (or the template), or a graphic one
  may not. }
procedure TControlListTest.TestOnlyGraphicControlsAreAccepted;
var
  L: TCLProbe;
begin
  L := NewList;
  AssertTrue('a TTyLabel', L.Allowed(TTyLabel));
  AssertTrue('a TShape', L.Allowed(TShape));
  AssertTrue('the button made for it', L.Allowed(TTyControlListButton));
  AssertFalse('a windowed TTyButton', L.Allowed(TTyButton));
  AssertFalse('a TPanel', L.Allowed(TPanel));
  AssertFalse('the template refuses one too',
    TTyControlListTemplate(L.ItemControls).CheckChildClassAllowed(TPanel, False));
  AssertTrue('and takes a graphic one',
    TTyControlListTemplate(L.ItemControls).CheckChildClassAllowed(TTyLabel, False));
end;

{ Red when the designer's item area is not ItemWidth x ItemHeight at the top left, or the
  internal bars could be designed or written. }
procedure TControlListTest.TestDesignerItemAreaAndInternalBars;
var
  F: THostForm;
  L: TCLProbe;
  r: TRect;
  i: Integer;
begin
  L := NewList(300, 200);
  L.ItemHeight := 30;
  L.ItemCount := 100;
  for i := 0 to L.ControlCount - 1 do
    if L.Controls[i] is TTyScrollBar then
    begin
      AssertTrue('an internal bar is never designed',
        csNoDesignVisible in L.Controls[i].ControlStyle);
      AssertTrue('nor written (owned by the list)', L.Controls[i].Owner = L);
    end;
  F := THostForm.CreateNew(nil);
  try
    TComponentAccess(F).SetDesigning(True, True);
    L := TCLProbe.Create(F);
    L.Parent := F;
    L.SetBounds(0, 0, 300, 200);
    L.ItemHeight := 40;
    AssertTrue('designing', csDesigning in L.ComponentState);
    r := L.DesignArea;
    AssertEquals('item area left', 0, r.Left);
    AssertEquals('item area top', 0, r.Top);
    AssertEquals('as tall as an item', 40, r.Bottom);
    AssertEquals('as wide as the list', L.ClientWidth, r.Right);
    L.ItemWidth := 120;
    AssertEquals('as wide as an item', 120, L.DesignArea.Right);
    AssertTrue('in the designer the controls are the list''s own', L.ItemControls = L);
  finally
    F.Free;
  end;
end;

{ Red when a form read at run time leaves the item's controls on the list (GetChildParent), or
  a form written in the designer does not carry them as the list's children. }
procedure TControlListTest.TestFormFileRoundTripPutsControlsInTheItem;
var
  Src, Dst: THostForm;
  MS: TMemoryStream;
  lbl: TTyLabel;
  btn: TTyControlListButton;
  L2: TTyControlList;
  c: TComponent;
  i: Integer;
begin
  Src := THostForm.CreateNew(nil);
  Dst := THostForm.CreateNew(nil);
  MS := TMemoryStream.Create;
  try
    Src.Name := 'HostForm1';
    TComponentAccess(Src).SetDesigning(True, True);
    Src.CL := TTyControlList.Create(Src);
    Src.CL.Name := 'CL';
    Src.CL.Parent := Src;
    Src.CL.ItemHeight := 44;
    Src.CL.ItemCount := 12345;
    lbl := TTyLabel.Create(Src);
    lbl.Name := 'Lbl';
    lbl.Caption := 'hello';
    lbl.SetBounds(7, 9, 50, 20);
    lbl.Parent := Src.CL;
    btn := TTyControlListButton.Create(Src);
    btn.Name := 'Btn';
    btn.SetBounds(100, 5, 60, 30);
    btn.Parent := Src.CL;
    AssertTrue('designed on the list', lbl.Parent = Src.CL);
    MS.WriteComponent(Src);
    MS.Position := 0;
    MS.ReadComponent(Dst);
    c := Dst.FindComponent('CL');
    AssertNotNull('the list', c);
    L2 := c as TTyControlList;
    AssertEquals('ItemHeight', 44, L2.ItemHeight);
    AssertEquals('ItemCount', 12345, L2.ItemCount);
    c := Dst.FindComponent('Lbl');
    AssertNotNull('the label', c);
    AssertTrue('in the item, not on the list', TControl(c).Parent = L2.ItemControls);
    AssertFalse('not on the list', TControl(c).Parent = L2);
    AssertEquals('where it was designed', 7, TControl(c).Left);
    AssertEquals('caption', 'hello', TTyLabel(c).Caption);
    c := Dst.FindComponent('Btn');
    AssertTrue('the button in the item too', TControl(c).Parent = L2.ItemControls);
    AssertTrue('and knows its list', TTyControlListButton(c).ControlList = L2);
    for i := 0 to L2.ControlCount - 1 do
      AssertTrue('the list itself holds only its scroll bar',
        L2.Controls[i] is TTyScrollBar);
  finally
    MS.Free;
    Dst.Free;
    Src.Free;
  end;
end;

{ Red when AddControlToItem takes a windowed control or ignores a graphic one. }
procedure TControlListTest.TestAddControlToItem;
var
  L: TCLProbe;
  lbl: TTyLabel;
  btn: TTyButton;
begin
  L := NewList;
  lbl := TTyLabel.Create(FForm);
  L.AddControlToItem(lbl);
  AssertTrue('in', lbl.Parent = L.ItemControls);
  btn := TTyButton.Create(FForm);
  L.AddControlToItem(btn);
  AssertNull('a windowed control is left alone', btn.Parent);
  btn.Free;
end;

{ TWideningForm }

procedure TWideningForm.Loaded;
begin
  (FindComponent('CL') as TControl).Width := 900;
  inherited Loaded;
end;

{ TScalingForm }

procedure TScalingForm.Loaded;
begin
  (FindComponent('CL') as TControl).AutoAdjustLayout(lapAutoAdjustForDPI, 96, 144, 0, 0);
  inherited Loaded;
end;

{ TControlListAnchorTest }

const
  { A label at the right, 10 from the edge of an item 720 wide; one held at both sides, 100 and
    120 from them. }
  CRightAndBoth =
    'object LRight: TTyLabel'#10 +
    '  Left = 610'#10'  Top = 5'#10'  Width = 100'#10'  Height = 20'#10 +
    '  AutoSize = False'#10 +
    '  Anchors = [akTop, akRight]'#10 +
    'end'#10 +
    'object LBoth: TShape'#10 +
    '  Left = 100'#10'  Top = 5'#10'  Width = 500'#10'  Height = 20'#10 +
    '  Anchors = [akLeft, akTop, akRight]'#10 +
    'end'#10 +
    'object LLeft: TTyLabel'#10 +
    '  Left = 7'#10'  Top = 5'#10'  Width = 80'#10'  Height = 20'#10 +
    '  AutoSize = False'#10 +
    'end'#10;

procedure TControlListAnchorTest.SetUp;
begin
  FList := TList.Create;
end;

procedure TControlListAnchorTest.TearDown;
var
  i: Integer;
begin
  for i := FList.Count - 1 downto 0 do TObject(FList[i]).Free;
  FreeAndNil(FList);
end;

function TControlListAnchorTest.LoadForm(const AListProps, AItem: string;
  AClass: TComponentClass): TForm;
var
  txt: TStringStream;
  bin: TMemoryStream;
begin
  if AClass = nil then AClass := THostForm;
  Result := TFormClass(AClass).CreateNew(nil);
  FList.Add(Result);
  txt := TStringStream.Create(
    'object HostForm1: THostForm'#10 +
    '  Left = 0'#10'  Top = 0'#10'  Width = 800'#10'  Height = 400'#10 +
    '  object CL: TTyControlList'#10 +
    '    Left = 0'#10'    Top = 0'#10'    Width = 720'#10'    Height = 300'#10 +
    '    ItemCount = 10'#10'    ItemHeight = 60'#10 + AListProps +
    AItem +
    '  end'#10 +
    'end'#10);
  bin := TMemoryStream.Create;
  try
    ObjectTextToBinary(txt, bin);
    bin.Position := 0;
    bin.ReadComponent(Result);
  finally
    bin.Free;
    txt.Free;
  end;
end;

function TControlListAnchorTest.ListOf(AForm: TForm): TTyControlList;
begin
  Result := AForm.FindComponent('CL') as TTyControlList;
end;

function TControlListAnchorTest.Part(AForm: TForm; const AName: string): TControl;
begin
  Result := AForm.FindComponent(AName) as TControl;
  AssertNotNull(AName + ' was read', Result);
  AssertTrue(AName + ' is in the item', Result.Parent = ListOf(AForm).ItemControls);
end;

function TControlListAnchorTest.ItemW(AForm: TForm): Integer;
begin
  with ListOf(AForm).ItemRect(0) do Result := Right - Left;
end;

function TControlListAnchorTest.ItemH(AForm: TForm): Integer;
begin
  with ListOf(AForm).ItemRect(0) do Result := Bottom - Top;
end;

procedure TControlListAnchorTest.CheckRight(const AWhat: string; AForm: TForm;
  const AName: string; ADistance, AWidth: Integer);
var
  c: TControl;
begin
  c := Part(AForm, AName);
  AssertEquals(AWhat + ': distance to the right edge', ADistance,
    ItemW(AForm) - c.Left - c.Width);
  AssertEquals(AWhat + ': width', AWidth, c.Width);
  AssertEquals(AWhat + ': the template is the item', ItemW(AForm), c.Parent.Width);
end;

procedure TControlListAnchorTest.CheckBothSides(const AWhat: string; AForm: TForm;
  const AName: string; ALeft, ARight: Integer);
var
  c: TControl;
begin
  c := Part(AForm, AName);
  AssertEquals(AWhat + ': left', ALeft, c.Left);
  AssertEquals(AWhat + ': distance to the right edge', ARight,
    ItemW(AForm) - c.Left - c.Width);
end;

procedure TControlListAnchorTest.FillCaption(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
begin
  TTyLabel((Sender as TControl).Owner.FindComponent('LAuto')).Caption := FCaption;
end;

procedure PaintOnce(AList: TTyControlList);
var
  b: TBitmap;
begin
  b := TBitmap.Create;
  try
    b.SetSize(AList.Width, AList.Height);
    AList.RenderTo(b.Canvas);
  finally
    b.Free;
  end;
end;

{ Red when a control anchored to the right stays where it was designed: at run time the item is
  narrower than the designed list (its padding, and the scroll bar ten items need) and follows
  the list's width. }
procedure TControlListAnchorTest.TestRightAnchorsFollowTheListsWidth;
var
  F: TForm;
  L: TTyControlList;
begin
  F := LoadForm('', CRightAndBoth);
  L := ListOf(F);
  AssertTrue('the scroll bar and the padding take their share', ItemW(F) < 720);
  CheckRight('loaded', F, 'LRight', 10, 100);
  CheckBothSides('loaded', F, 'LBoth', 100, 120);
  AssertEquals('a control at the left stays', 7, Part(F, 'LLeft').Left);
  L.Width := 800;
  CheckRight('wider', F, 'LRight', 10, 100);
  CheckBothSides('wider', F, 'LBoth', 100, 120);
  PaintOnce(L);
  CheckRight('wider and painted', F, 'LRight', 10, 100);
  L.Width := 400;
  CheckRight('narrower', F, 'LRight', 10, 100);
  CheckBothSides('narrower', F, 'LBoth', 100, 120);
  { Without a scroll bar the item is wider; the distance is the same. }
  L.ItemCount := 2;
  CheckRight('without the bar', F, 'LRight', 10, 100);
  AssertEquals('a control at the left stays to the end', 7, Part(F, 'LLeft').Left);
end;

{ Red when a control anchored to the bottom of the item does not follow the item's height. }
procedure TControlListAnchorTest.TestBottomAnchorsFollowTheItemHeight;
var
  F: TForm;
  c: TControl;
begin
  F := LoadForm('',
    'object LBottom: TShape'#10 +
    '  Left = 10'#10'  Top = 30'#10'  Width = 50'#10'  Height = 22'#10 +
    '  Anchors = [akLeft, akBottom]'#10 +
    'end'#10 +
    'object LTall: TShape'#10 +
    '  Left = 70'#10'  Top = 4'#10'  Width = 50'#10'  Height = 50'#10 +
    '  Anchors = [akLeft, akTop, akBottom]'#10 +
    'end'#10);
  ListOf(F).ItemHeight := 100;
  c := Part(F, 'LBottom');
  AssertEquals('distance to the bottom', 8, ItemH(F) - c.Top - c.Height);
  AssertEquals('height', 22, c.Height);
  c := Part(F, 'LTall');
  AssertEquals('top', 4, c.Top);
  AssertEquals('distance to the bottom, held at both', 6, ItemH(F) - c.Top - c.Height);
end;

{ Red when the item of a list with an ItemWidth is taken to be as wide as the list. }
procedure TControlListAnchorTest.TestADesignedItemWidthIsTheItem;
const
  CItem =
    'object LRight: TTyLabel'#10 +
    '  Left = 130'#10'  Top = 5'#10'  Width = 60'#10'  Height = 20'#10 +
    '  AutoSize = False'#10 +
    '  Anchors = [akTop, akRight]'#10 +
    'end'#10;
  CLayouts: array[0..2] of string = ('cltSingle', 'cltMultiTopToBottom', 'cltMultiLeftToRight');
var
  F: TForm;
  L: TTyControlList;
  i: Integer;
begin
  for i := 0 to High(CLayouts) do
  begin
    F := LoadForm('    ItemWidth = 200'#10'    ColumnLayout = ' + CLayouts[i] + #10, CItem);
    L := ListOf(F);
    AssertEquals(CLayouts[i] + ': the item', 200, MulDiv(ItemW(F), 96, L.Font.PixelsPerInch));
    CheckRight(CLayouts[i], F, 'LRight', 10, 60);
    L.Width := 800;
    CheckRight(CLayouts[i] + ', wider list', F, 'LRight', 10, 60);
    L.ItemWidth := 260;
    CheckRight(CLayouts[i] + ', wider item', F, 'LRight', 10, 60);
  end;
end;

{ Red when the margins around an item count as part of what was designed: the designer shows
  the item without them. }
procedure TControlListAnchorTest.TestMarginsAreNotPartOfTheDesignedItem;
var
  F: TForm;
begin
  F := LoadForm('    ItemMargins.Left = 12'#10'    ItemMargins.Right = 25'#10, CRightAndBoth);
  CheckRight('with margins', F, 'LRight', 10, 100);
  CheckBothSides('with margins', F, 'LBoth', 100, 120);
end;

{ Red when the px in a form that was designed at 150% are taken for those of 100%: there an
  ItemWidth of 200 is an item of 300 px, and the label stands 15 from its edge. }
procedure TControlListAnchorTest.TestDesignedAtAnotherResolution;
var
  F: TForm;
  txt: TStringStream;
  bin: TMemoryStream;
begin
  F := THostForm.CreateNew(nil);
  FList.Add(F);
  txt := TStringStream.Create(
    'object HostForm1: THostForm'#10'  Width = 1200'#10'  Height = 600'#10 +
    '  DesignTimePPI = 144'#10 +
    '  object CL: TTyControlList'#10'    Width = 1080'#10'    Height = 450'#10 +
    '    ItemCount = 10'#10'    ItemHeight = 60'#10'    ItemWidth = 200'#10 +
    '    object LCorner: TTyLabel'#10 +
    '      Left = 195'#10'      Top = 51'#10'      Width = 90'#10'      Height = 30'#10 +
    '      AutoSize = False'#10 +
    '      Anchors = [akRight, akBottom]'#10 +
    '    end'#10'  end'#10'end'#10);
  bin := TMemoryStream.Create;
  try
    ObjectTextToBinary(txt, bin);
    bin.Position := 0;
    bin.ReadComponent(F);
  finally
    bin.Free;
    txt.Free;
  end;
  CheckRight('designed at 150%', F, 'LCorner', 15, 90);
  AssertEquals('and to the bottom edge', 9, ItemH(F) - Part(F, 'LCorner').Top - 30);
end;

{ Red when a form scaled right after it was read (another screen's resolution) leaves the
  controls where the unscaled item had them: the template and the controls are scaled, and
  the controls laid out for the scaled item. }
procedure TControlListAnchorTest.TestScaledForm;
var
  F: TForm;
  wide: Integer;
begin
  F := LoadForm('', CRightAndBoth);
  if F.Font.PixelsPerInch <> 96 then Ignore('needs a screen of 96 px per inch');
  wide := ItemW(F);
  F.AutoAdjustLayout(lapAutoAdjustForDPI, 96, 144, 800, 1200);
  AssertTrue('the item grew', ItemW(F) > wide + 300);
  CheckRight('150%', F, 'LRight', 15, 150);
  CheckBothSides('150%', F, 'LBoth', 150, 180);
  ListOf(F).Width := 700;
  CheckRight('150% and narrower', F, 'LRight', 15, 150);
  CheckBothSides('150% and narrower', F, 'LBoth', 150, 180);
end;

{ The same for a form that was painted before, moved to another screen. }
procedure TControlListAnchorTest.TestScaledFormAfterAPaint;
var
  F: TForm;
begin
  F := LoadForm('', CRightAndBoth);
  if F.Font.PixelsPerInch <> 96 then Ignore('needs a screen of 96 px per inch');
  ListOf(F).Width := 760;
  PaintOnce(ListOf(F));
  F.AutoAdjustLayout(lapAutoAdjustForDPI, 96, 144, 800, 1200);
  CheckRight('150%', F, 'LRight', 15, 150);
  CheckBothSides('150%', F, 'LBoth', 150, 180);
  F.AutoAdjustLayout(lapAutoAdjustForDPI, 144, 96, 1200, 800);
  CheckRight('and back', F, 'LRight', 10, 100);
  CheckBothSides('and back', F, 'LBoth', 100, 120);
end;

{ Red when the controls are scaled in an item that already has its new size: scaled down, a
  control held at both sides had no width left there, was cut to 0, and the distance LCL then
  worked out of it stayed for good. It takes a list with a font of its own: one with its
  parent's gets the old resolution back for a moment, and the item its old size with it. }
procedure TControlListAnchorTest.TestScaledDownAndUpAgain;
const
  CItem =
    'object LWide: TShape'#10 +
    '  Left = 60'#10'  Top = 4'#10'  Width = 80'#10'  Height = 20'#10 +
    '  Anchors = [akLeft, akTop, akRight]'#10 +
    'end'#10 +
    'object LTall: TShape'#10 +
    '  Left = 4'#10'  Top = 20'#10'  Width = 20'#10'  Height = 8'#10 +
    '  Anchors = [akLeft, akTop, akBottom]'#10 +
    'end'#10 +
    'object LLeast: TShape'#10 +
    '  Left = 150'#10'  Top = 4'#10'  Width = 50'#10'  Height = 20'#10 +
    '  Constraints.MinWidth = 40'#10 +
    '  Anchors = [akLeft, akTop, akRight]'#10 +
    'end'#10;
  CNames: array[0..2] of string = ('LWide', 'LTall', 'LLeast');
  CFonts: array[0..1] of string = ('',
    '    ParentFont = False'#10 + '    Font.Height = -12'#10 + '    Font.Name = ''Arial'''#10);
var
  F: TForm;
  at100, at150, at200, what: string;
  i: Integer;

  function Bounds: string;
  var
    n: string;
  begin
    Result := '';
    for n in CNames do
      with Part(F, n) do
        Result := Result + Format('%s %d,%d %dx%d  ', [n, Left, Top, Width, Height]);
  end;

  procedure Scale(AFrom, ATo: Integer);
  begin
    F.AutoAdjustLayout(lapAutoAdjustForDPI, AFrom, ATo, 0, 0);
  end;

begin
  for i := 0 to High(CFonts) do
  begin
    what := Format('font %d: ', [i]);
    F := LoadForm('    ItemWidth = 400'#10 + CFonts[i], CItem);
    if F.Font.PixelsPerInch <> 96 then Ignore('needs a screen of 96 px per inch');
    at100 := Bounds;
    AssertEquals(what + 'as designed',
      'LWide 60,4 80x20  LTall 4,20 20x8  LLeast 150,4 50x20  ', at100);
    Scale(96, 144);
    at150 := Bounds;
    AssertEquals(what + '150%',
      'LWide 90,6 120x30  LTall 6,30 30x12  LLeast 225,6 75x30  ', at150);
    Scale(144, 96);
    AssertEquals(what + 'back from 150%', at100, Bounds);
    Scale(96, 192);
    at200 := Bounds;
    AssertEquals(what + '200%',
      'LWide 120,8 160x40  LTall 8,40 40x16  LLeast 300,8 100x40  ', at200);
    Scale(192, 96);
    AssertEquals(what + 'back from 200%', at100, Bounds);
    Scale(96, 144);
    AssertEquals(what + '150% again', at150, Bounds);
    { The distances still are the ones that count: a wider item keeps them. }
    ListOf(F).ItemWidth := 500;
    CheckBothSides(what + '150%, a wider item', F, 'LWide', 90, 390);
  end;
end;

{ Red when the item is measured on the list as it is once the form was loaded instead of on the
  list as it was read. }
procedure TControlListAnchorTest.TestTheListsWidthMayChangeWhileTheFormLoads;
var
  F: TForm;
begin
  F := LoadForm('', CRightAndBoth, TWideningForm);
  AssertEquals('widened while loading', 900, ListOf(F).Width);
  CheckRight('widened', F, 'LRight', 10, 100);
  CheckBothSides('widened', F, 'LBoth', 100, 120);
end;

{ Red when a control notes its distances between being scaled and being laid out again. }
procedure TControlListAnchorTest.TestScaledWhileTheFormLoads;
var
  F: TForm;
begin
  F := LoadForm('', CRightAndBoth, TScalingForm);
  AssertEquals('scaled while loading', 1080, ListOf(F).Width);
  CheckRight('scaled', F, 'LRight', 15, 150);
  CheckBothSides('scaled', F, 'LBoth', 150, 180);
end;

{ Red when a control that is hidden in the form file misses what happens to the list while the
  form is read: LCL notes in its Loaded where it is, and lays the others out only. }
procedure TControlListAnchorTest.TestHiddenWhileTheFormLoads;
const
  CHidden =
    'object LHidden: TShape'#10 +
    '  Left = 610'#10'  Top = 5'#10'  Width = 100'#10'  Height = 20'#10 +
    '  Anchors = [akTop, akRight]'#10'  Visible = False'#10 +
    'end'#10 +
    'object LHiddenBoth: TShape'#10 +
    '  Left = 100'#10'  Top = 5'#10'  Width = 500'#10'  Height = 20'#10 +
    '  Anchors = [akLeft, akTop, akRight]'#10'  Visible = False'#10 +
    'end'#10 +
    'object LFirst: TShape'#10 +
    '  Left = 0'#10'  Width = 30'#10'  Align = alLeft'#10'  Visible = False'#10 +
    'end'#10 +
    'object LSecond: TShape'#10 +
    '  Left = 30'#10'  Width = 20'#10'  Align = alLeft'#10'  Visible = False'#10 +
    'end'#10 +
    'object LThird: TShape'#10 +
    '  Left = 50'#10'  Width = 40'#10'  Align = alLeft'#10 +
    'end'#10;
var
  F: TForm;
  k: Integer;
begin
  for k := 0 to 3 do
  begin
    case k of
      0: F := LoadForm('', CHidden);
      1: F := LoadForm('', CHidden, TWideningForm);
      2: F := LoadForm('', CHidden, TScalingForm);
    else F := LoadForm('    ItemWidth = 720'#10, CHidden, TScalingForm);   { no other size later }
    end;
    if k >= 2 then
    begin
      CheckRight('scaled', F, 'LHidden', 15, 150);
      CheckBothSides('scaled', F, 'LHiddenBoth', 150, 180);
    end
    else
    begin
      CheckRight(Format('form %d', [k]), F, 'LHidden', 10, 100);
      CheckBothSides(Format('form %d', [k]), F, 'LHiddenBoth', 100, 120);
    end;
    PaintOnce(ListOf(F));
    AssertEquals(Format('form %d: alone at the left', [k]), 0, Part(F, 'LThird').Left);
    Part(F, 'LFirst').Visible := True;
    Part(F, 'LSecond').Visible := True;
    PaintOnce(ListOf(F));
    AssertEquals(Format('form %d: the first', [k]), 0, Part(F, 'LFirst').Left);
    AssertEquals(Format('form %d: the second', [k]), Part(F, 'LFirst').Width,
      Part(F, 'LSecond').Left);
    AssertEquals(Format('form %d: the third', [k]),
      Part(F, 'LSecond').Left + Part(F, 'LSecond').Width, Part(F, 'LThird').Left);
  end;
end;

{ Red when the template takes the run-time item's size before a control was told that it was
  loaded: an inherited form that adds a control to the list of its ancestor reads the list
  first, and Loaded reaches the list before the control. }
procedure TControlListAnchorTest.TestControlsAddedByAnInheritedForm;

  procedure ReadInto(AForm: TForm; const AText: string);
  var
    txt: TStringStream;
    bin: TMemoryStream;
  begin
    txt := TStringStream.Create(AText);
    bin := TMemoryStream.Create;
    try
      ObjectTextToBinary(txt, bin);
      bin.Position := 0;
      bin.ReadComponent(AForm);
    finally
      bin.Free;
      txt.Free;
    end;
  end;

var
  F: TForm;
begin
  F := THostForm.CreateNew(nil);
  FList.Add(F);
  BeginGlobalLoading;
  try
    ReadInto(F,
      'object HostForm1: THostForm'#10'  Width = 800'#10'  Height = 400'#10 +
      '  object CL: TTyControlList'#10'    Width = 500'#10'    Height = 300'#10 +
      '    ItemCount = 10'#10'    ItemHeight = 60'#10'  end'#10'end'#10);
    ReadInto(F,
      'inherited HostForm1: THostForm'#10 +
      '  inherited CL: TTyControlList'#10'    Width = 720'#10 + CRightAndBoth + '  end'#10 +
      'end'#10);
    NotifyGlobalLoading;
  finally
    EndGlobalLoading;
  end;
  AssertEquals('the inherited form''s list', 720, ListOf(F).Width);
  CheckRight('inherited', F, 'LRight', 10, 100);
  CheckBothSides('inherited', F, 'LBoth', 100, 120);
end;

{ Red when Align stops working in the item, or a label that sizes itself to its caption leaves
  the edge it is anchored to. }
procedure TControlListAnchorTest.TestAlignAndAutoSizeAsBefore;
var
  F: TForm;
  L: TTyControlList;
  c: TControl;
  w0: Integer;
begin
  F := LoadForm('',
    'object LClient: TShape'#10 +
    '  Left = 0'#10'  Top = 0'#10'  Width = 690'#10'  Height = 60'#10'  Align = alClient'#10 +
    'end'#10 +
    'object LSide: TShape'#10 +
    '  Left = 690'#10'  Top = 0'#10'  Width = 30'#10'  Height = 60'#10'  Align = alRight'#10 +
    'end'#10 +
    'object LAuto: TTyLabel'#10 +
    '  Left = 660'#10'  Top = 5'#10'  Width = 40'#10'  Height = 20'#10 +
    '  Caption = ''Name'''#10 +
    '  AutoSize = True'#10 +
    '  Anchors = [akTop, akRight]'#10 +
    'end'#10);
  L := ListOf(F);
  L.OnBeforeDrawItem := @FillCaption;
  FCaption := 'WW';
  L.Width := 800;
  PaintOnce(L);
  c := Part(F, 'LSide');
  AssertEquals('alRight: width', 30, c.Width);
  AssertEquals('alRight: at the edge', ItemW(F), c.Left + c.Width);
  AssertEquals('alRight: as tall as the item', ItemH(F), c.Height);
  c := Part(F, 'LClient');
  AssertEquals('alClient: the rest', ItemW(F) - 30, c.Width);
  c := Part(F, 'LAuto');
  AssertTrue('sizes itself', TTyLabel(c).AutoSize);
  w0 := c.Width;
  AssertEquals('AutoSize: at its distance', 20, ItemW(F) - c.Left - c.Width);
  FCaption := 'WWWWWWWW';
  L.Invalidate;
  PaintOnce(L);
  AssertTrue('AutoSize: wider with its caption', c.Width > w0 + 20);
  AssertEquals('AutoSize: and still at its distance', 20, ItemW(F) - c.Left - c.Width);
end;

{ Red when a control put into the item in code measures its distance to anything but the item
  as it is at that moment. }
procedure TControlListAnchorTest.TestTemplateBuiltInCode;
var
  F: TForm;
  L: TTyControlList;
  a, b: TShape;
begin
  F := THostForm.CreateNew(nil);
  FList.Add(F);
  L := TTyControlList.Create(F);
  L.Parent := F;
  L.SetBounds(0, 0, 500, 300);
  L.ItemHeight := 60;
  L.ItemCount := 10;
  L.Name := 'CL';
  a := TShape.Create(F);
  a.Name := 'A';
  a.Anchors := [akTop, akRight];
  a.SetBounds(ItemW(F) - 60, 5, 50, 20);
  L.AddControlToItem(a);
  b := TShape.Create(F);
  b.Name := 'B';
  b.Parent := L.ItemControls;
  b.SetBounds(20, 5, ItemW(F) - 100, 20);
  b.Anchors := [akLeft, akTop, akRight];
  L.Width := 700;
  CheckRight('added', F, 'A', 10, 50);
  CheckBothSides('put on the template', F, 'B', 20, 80);
  PaintOnce(L);
  CheckRight('added, painted', F, 'A', 10, 50);
  CheckBothSides('put on the template, painted', F, 'B', 20, 80);
end;

{ Red when a control that is added to an item of the right size, or given another Align there,
  is not laid out: nothing but the change itself asks for it. }
procedure TControlListAnchorTest.TestAlignSetInCodeTakesEffect;
var
  F: TForm;
  L: TTyControlList;
  s: TShape;
begin
  F := LoadForm('', CRightAndBoth);
  L := ListOf(F);
  PaintOnce(L);
  s := TShape.Create(F);
  s.Name := 'S';
  s.Width := 30;
  s.Align := alRight;
  L.AddControlToItem(s);
  PaintOnce(L);
  AssertEquals('added: at the right edge', ItemW(F), s.Left + s.Width);
  AssertEquals('added: as high as the item', ItemH(F), s.Height);
  s.Align := alLeft;
  PaintOnce(L);
  AssertEquals('another Align: at the left edge', 0, s.Left);
end;

{ Red when a control is moved in code after the list changed its size, and the next painting
  moves it again: the item must have its new size as soon as the list has. }
procedure TControlListAnchorTest.TestBoundsSetInCodeStayWhereTheyArePut;
var
  F: TForm;
  L: TTyControlList;
  c: TControl;
begin
  F := LoadForm('', CRightAndBoth);
  L := ListOf(F);
  PaintOnce(L);
  { Asked for first: nothing after the resize touches the list or its template. }
  c := Part(F, 'LRight');
  L.Width := 600;
  c.Left := 300;
  PaintOnce(L);
  AssertEquals('where it was put', 300, c.Left);
end;

{ Red when a form written at run time carries the positions of the run-time item: read again,
  the controls would stand a scroll bar's width further from the edge each time. }
procedure TControlListAnchorTest.TestWrittenAtRunTimeAndReadBack;
var
  F, G: TForm;
  ms: TMemoryStream;
  c: TControl;
  before: Integer;
begin
  F := LoadForm('', CRightAndBoth);
  F.Name := 'HostForm1';
  PaintOnce(ListOf(F));
  c := Part(F, 'LRight');
  before := c.Left;
  ms := TMemoryStream.Create;
  try
    ms.WriteComponent(F);
    AssertEquals('writing moves nothing', before, c.Left);
    G := THostForm.CreateNew(nil);
    FList.Add(G);
    ms.Position := 0;
    ms.ReadComponent(G);
  finally
    ms.Free;
  end;
  CheckRight('read back', G, 'LRight', 10, 100);
  CheckBothSides('read back', G, 'LBoth', 100, 120);
end;

{ Red when the designer moves a control: there the item is the designed list, and the positions
  in the form file are the ones shown. }
procedure TControlListAnchorTest.TestTheDesignerKeepsThePositions;
var
  F: THostForm;
  txt: TStringStream;
  bin: TMemoryStream;
  c: TControl;
begin
  F := THostForm.CreateNew(nil);
  FList.Add(F);
  TComponentAccess(F).SetDesigning(True, True);
  txt := TStringStream.Create(
    'object HostForm1: THostForm'#10'  Width = 800'#10'  Height = 400'#10 +
    '  object CL: TTyControlList'#10'    Width = 720'#10'    Height = 300'#10 +
    '    ItemCount = 10'#10'    ItemHeight = 60'#10 + CRightAndBoth + '  end'#10'end'#10);
  bin := TMemoryStream.Create;
  try
    ObjectTextToBinary(txt, bin);
    bin.Position := 0;
    bin.ReadComponent(F);
  finally
    bin.Free;
    txt.Free;
  end;
  c := F.FindComponent('LRight') as TControl;
  AssertTrue('designed on the list', c.Parent = F.FindComponent('CL'));
  AssertEquals('left', 610, c.Left);
  AssertEquals('width', 100, c.Width);
end;

{ TControlListRowLayoutTest }

type
  { Lets a test see every layout of the template: LCL asks for the place of an alCustom control
    in each one. }
  TTemplateAccess = class(TWinControl);


procedure TRowList.Down(X, Y: Integer);
begin
  MouseDown(mbLeft, [], X, Y);
end;

procedure TRowList.Up(X, Y: Integer);
begin
  MouseUp(mbLeft, [], X, Y);
end;

procedure TRowList.Press(X, Y: Integer);
begin
  Down(X, Y);
  Up(X, Y);
end;

procedure TRowList.MoveTo(X, Y: Integer);
begin
  MouseMove([], X, Y);
end;

function TRowList.HintZone(X, Y: Integer): TRect;
var
  info: THintInfo;
begin
  info := Default(THintInfo);
  info.HintControl := Self;
  info.CursorPos := Point(X, Y);
  info.CursorRect := ClientRect;
  info.HintStr := 'x';
  Perform(CM_HINTSHOW, 0, LParam(PtrUInt(@info)));
  Result := info.CursorRect;
end;

procedure TControlListRowLayoutTest.SetUp;
begin
  FForm := THostForm.CreateNew(nil);
  FList := TRowList.Create(FForm);
  FList.Parent := FForm;
  FList.SetBounds(0, 0, 400, 300);
  FList.ItemHeight := 50;
  FList.ItemCount := 100;
  FImage := TShape.Create(FForm);
  FImage.SetBounds(0, 0, 60, 50);
  FImage.Align := alLeft;
  FList.AddControlToItem(FImage);
  FText := TTyLabel.Create(FForm);
  FText.AutoSize := False;
  FText.Align := alClient;
  FList.AddControlToItem(FText);
  FList.OnBeforeDrawItem := @HideOnOdd;
  FList.OnAfterDrawItem := @NoteBounds;
end;

procedure TControlListRowLayoutTest.TearDown;
var
  i: Integer;
begin
  FreeAndNil(FForm);
  FButton := nil;
  FPainted := 0;
  FLayouts := 0;
  FPressed := 0;
  FReleased := 0;
  FFlip := False;
  FLabel := nil;
  for i := 0 to High(FSeen) do FSeen[i] := '';
end;

procedure TControlListRowLayoutTest.HideOnOdd(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
begin
  FImage.Visible := not Odd(Index);
  FText.Caption := IntToStr(Index);
end;

procedure TControlListRowLayoutTest.ButtonWhenHot(Sender: TObject; ACanvas: TCanvas;
  Index: Integer; ARect: TRect; AState: TOwnerDrawState);
begin
  FButton.Visible := odHotLight in AState;
end;

procedure TControlListRowLayoutTest.FillOnly(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
begin
  FText.Caption := 'row ' + IntToStr(Index);
  FButton.Caption := IntToStr(Index);
  FButton.ImageIndex := Index mod 3;
  (FForm.FindComponent('Picture') as TTyImage).ImageIndex := Index mod 3;
end;

procedure TControlListRowLayoutTest.NoteBounds(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
begin
  Inc(FPainted);
  FSeen[Index] := Format('image %s, text %d..%d', [BoolToStr(FImage.Visible, True), FText.Left,
    FText.Left + FText.Width]);
end;

procedure TControlListRowLayoutTest.OffOnOdd(Sender: TObject; AIndex: Integer;
  AControl: TControl; var AEnabled: Boolean);
begin
  AEnabled := not Odd(AIndex);
end;

procedure TControlListRowLayoutTest.CountLayout(Sender: TWinControl; Control: TControl;
  var NewLeft, NewTop, NewWidth, NewHeight: Integer; var AlignRect: TRect;
  AlignInfo: TAlignInfo);
begin
  Inc(FLayouts);
end;

procedure TControlListRowLayoutTest.NotePress(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  FPressed := X;
end;

procedure TControlListRowLayoutTest.Paint;
begin
  PaintOnce(FList);
end;

function TControlListRowLayoutTest.At(AIndex, AX: Integer): TControl;
var
  r: TRect;
begin
  r := FList.ItemRect(AIndex);
  Result := FList.ItemControlAtPos(AIndex, r.Left + AX, (r.Top + r.Bottom) div 2);
end;

procedure TControlListRowLayoutTest.CheckRows(const AWhat: string; AFirst, ALast: Integer);
var
  i, w: Integer;
begin
  w := FList.ItemRect(0).Right - FList.ItemRect(0).Left;
  for i := AFirst to ALast do
    if Odd(i) then
      AssertEquals(Format('%s: row %d', [AWhat, i]), Format('image False, text 0..%d', [w]),
        FSeen[i])
    else
      AssertEquals(Format('%s: row %d', [AWhat, i]), Format('image True, text 60..%d', [w]),
        FSeen[i]);
end;

{ Red when a row is painted in the layout of the row that was painted before it, or of the last
  one of the painting before: the image takes its room in the rows that show it, and only
  there. }
procedure TControlListRowLayoutTest.TestEveryRowIsLaidOutFromItsOwnState;
begin
  Paint;
  CheckRows('first', 0, 5);
  FList.Invalidate;
  Paint;
  CheckRows('again', 0, 5);
  FList.ScrollPos := 50;
  Paint;
  CheckRows('scrolled', 0, 6);
  FList.RowCache := False;
  Paint;
  CheckRows('without the cache', 1, 6);
end;

{ Red when what a row looks like depends on which rows are painted with it. }
procedure TControlListRowLayoutTest.TestOneRowPaintedAloneIsLaidOutTheSame;
var
  i: Integer;
begin
  Paint;
  for i := 5 downto 0 do
  begin
    FSeen[i] := '';
    FList.UpdateItem(i);
    FPainted := 0;
    Paint;
    AssertEquals('only that row', 1, FPainted);
    CheckRows('alone', i, i);
  end;
end;

{ Red when the list looks for a control where the last painted row has it. Row 5 is painted
  last: there the text covers the whole item and the image is hidden. }
procedure TControlListRowLayoutTest.TestAControlIsFoundWhereItsRowShowsIt;
var
  cache: Boolean;
begin
  for cache := True downto False do
  begin
    FList.RowCache := cache;
    FList.Invalidate;
    Paint;
    AssertTrue('row 4 shows the image', At(4, 30) = FImage);
    AssertTrue('and the text beside it', At(4, 100) = FText);
    AssertTrue('row 3 does not', At(3, 30) = FText);
    AssertTrue('visible in row 4', FList.IsControlVisible(4, FImage));
    AssertFalse('hidden in row 3', FList.IsControlVisible(3, FImage));
    AssertTrue('row 5 neither', At(5, 30) = FText);
    AssertTrue('and row 0 again', At(0, 30) = FImage);
    FList.Invalidate;
    AssertTrue('the same before the next painting', At(4, 30) = FImage);
    AssertTrue('for both kinds of row', At(3, 30) = FText);
  end;
end;

{ Red when a row that just came into view is looked up in another row's layout. }
procedure TControlListRowLayoutTest.TestARowThatWasNotPaintedYetIsFoundRight;
var
  n: Integer;
begin
  Paint;
  FList.ScrollPos := 50 * 20;
  AssertTrue('row 22 shows the image', At(22, 30) = FImage);
  AssertTrue('row 23 does not', At(23, 30) = FText);
  { The picture made for the last answer is the one the next painting uses. }
  FPainted := 0;
  Paint;
  AssertEquals('the other rows', 5, FPainted);
  CheckRows('scrolled', 20, 25);
  FPainted := 0;
  for n := 20 to 25 do At(n, 30);
  AssertEquals('nothing is painted for a row that was', 0, FPainted);
  FButton := TTyControlListButton.Create(FForm);
  FButton.Width := 70;
  FButton.Align := alRight;
  FList.AddControlToItem(FButton);
  FList.Invalidate;
  Paint;
  AssertTrue('setup: at the right', At(21, 350) = FButton);
  FList.Width := 300;
  AssertTrue('a narrower list: not looked up in the old size', At(21, 250) = FButton);
end;

{ Red when the layout a row had in another state is the one that is asked: the button shows in
  the hot row only. }
procedure TControlListRowLayoutTest.TestALayoutThatFollowsTheRowsState;
var
  r: TRect;
  x: Integer;
begin
  FButton := TTyControlListButton.Create(FForm);
  FButton.SetBounds(0, 0, 70, 50);
  FButton.Align := alRight;
  FList.AddControlToItem(FButton);
  FImage.Visible := False;
  FList.OnBeforeDrawItem := @ButtonWhenHot;
  Paint;
  r := FList.ItemRect(2);
  x := r.Right - r.Left - 30;
  AssertTrue('at rest there is text there', At(2, x) = FText);
  TRowList(FList).MoveTo(r.Left + 100, r.Top + 25);
  AssertEquals('hot', 2, FList.HotItemIndex);
  Paint;
  AssertTrue('hot, the button', At(2, x) = FButton);
  AssertTrue('and nowhere else', At(3, x) = FText);
  r := FList.ItemRect(4);
  TRowList(FList).MoveTo(r.Left + 100, r.Top + 25);
  Paint;
  AssertTrue('the pointer went on', At(4, x) = FButton);
  AssertTrue('and took it along', At(2, x) = FText);
end;

{ Red when a press in one row is passed to the button in the coordinates of another. }
procedure TControlListRowLayoutTest.TestAPressReachesTheButtonAtItsPlaceInTheRow;
var
  r: TRect;
begin
  FButton := TTyControlListButton.Create(FForm);
  FButton.Width := 70;
  FButton.Align := alLeft;
  FButton.OnMouseDown := @NotePress;
  FButton.OnMouseUp := @NoteRelease;
  FList.AddControlToItem(FButton);
  FButton.Left := 60;   // after the image
  FText.Visible := False;
  Paint;
  r := FList.ItemRect(4);
  AssertTrue('setup: behind the image in row 4', At(4, 70) = FButton);
  AssertTrue('setup: at the start in row 5', At(5, 10) = FButton);
  TRowList(FList).Down(r.Left + 75, r.Top + 25);
  AssertEquals('15 into the button', 15, FPressed);
  { The list is painted while the button is held; row 5 is the last one again. }
  FList.Invalidate;
  Paint;
  TRowList(FList).Up(r.Left + 80, r.Top + 25);
  AssertEquals('released 20 into it', 20, FReleased);
  { Row 5 has it at the start, which is not where the item has it at rest. }
  r := FList.ItemRect(5);
  TRowList(FList).Down(r.Left + 15, r.Top + 25);
  AssertEquals('15 into the button of row 5', 15, FPressed);
  FList.Invalidate;
  Paint;
  TRowList(FList).Up(r.Left + 20, r.Top + 25);
  AssertEquals('released 20 into that', 20, FReleased);
end;

{ Red when the rect a hint holds for is the control's place in another row. }
procedure TControlListRowLayoutTest.TestTheHintZoneIsTheControlsPlaceInTheRow;
var
  r, zone: TRect;
begin
  Paint;
  r := FList.ItemRect(4);
  zone := TRowList(FList).HintZone(r.Left + 100, r.Top + 25);
  AssertEquals('from behind the image', r.Left + 60, zone.Left);
  AssertEquals('to the end of the item', r.Right, zone.Right);
  zone := TRowList(FList).HintZone(r.Left + 30, r.Top + 25);
  AssertEquals('the image''s own place', r.Left + 60, zone.Right);
  r := FList.ItemRect(5);
  zone := TRowList(FList).HintZone(r.Left + 100, r.Top + 25);
  AssertEquals('without the image, from the start', r.Left, zone.Left);
end;

{ Red when what is kept of a row outlives a control of the item. }
procedure TControlListRowLayoutTest.TestARemovedControlIsForgotten;
var
  s: TShape;
begin
  Paint;
  AssertTrue('setup', At(4, 30) = FImage);
  FreeAndNil(FImage);
  FList.OnBeforeDrawItem := nil;
  FList.OnAfterDrawItem := nil;
  AssertTrue('the text is found', At(4, 100) = FText);
  s := TShape.Create(FForm);
  s.SetBounds(300, 0, 20, 50);
  FList.AddControlToItem(s);
  FText.Visible := False;
  FList.Invalidate;
  AssertTrue('a control that came later is found', At(4, 310) = s);
  AssertNull('at its own place only', At(4, 30));
end;

{ Red when a painting lays the item out for every row although nothing in it asks for that. }
procedure TControlListRowLayoutTest.TestFillingTheRowsAsksForNoLayout;
var
  c: TShape;
  img: TTyImage;
begin
  FButton := TTyControlListButton.Create(FForm);
  FButton.SetBounds(200, 5, 60, 30);
  FList.AddControlToItem(FButton);
  img := TTyImage.Create(FForm);
  img.Name := 'Picture';
  img.AutoSize := False;
  img.SetBounds(270, 5, 30, 30);
  FList.AddControlToItem(img);
  c := TShape.Create(FForm);
  c.SetBounds(0, 0, 10, 10);
  c.Align := alCustom;
  FList.AddControlToItem(c);
  TTemplateAccess(FList.ItemControls).OnAlignPosition := @CountLayout;
  FList.OnBeforeDrawItem := @FillOnly;
  At(0, 1);   { a question lays the item out, whose controls are new }
  FLayouts := 0;
  Paint;
  AssertTrue('setup: rows were painted', FPainted >= 6);
  AssertEquals('the first painting: no layout', 0, FLayouts);
  FLayouts := 0;
  FPainted := 0;
  FList.Invalidate;
  Paint;
  AssertEquals('setup: all of them again', 6, FPainted);
  AssertEquals('captions and image indexes: no layout', 0, FLayouts);
  FList.Width := 380;   { the item is laid out for that }
  FLayouts := 0;
  Paint;
  AssertEquals('nor after another size', 0, FLayouts);
  FList.Width := 400;
  { The labels of a selected row are lent another colour, a button may be turned off for one row,
    and a control is hidden, but in every row. }
  FLabel := TLabel.Create(FForm);
  FLabel.AutoSize := False;
  FLabel.SetBounds(310, 5, 30, 30);
  FList.AddControlToItem(FLabel);
  img.Visible := False;
  FList.MultiSelect := True;
  FList.SelectAll;
  FList.OnEnableControl := @OffOnOdd;
  FList.Invalidate;
  Paint;
  FLayouts := 0;
  FPainted := 0;
  FList.Invalidate;
  Paint;
  AssertEquals('setup: all of them, selected', 6, FPainted);
  AssertEquals('nor for the look of a row', 0, FLayouts);
  img.Visible := True;
  { One that does ask gets one for each row that changes it, and none for the others. }
  FList.OnBeforeDrawItem := @HideOnOdd;
  FList.Invalidate;
  Paint;
  AssertTrue('shown and hidden in turn', (FLayouts >= 5) and (FLayouts <= 12));
end;

{ Red when a change of the scale lays the item out for the sizes in between as well, while the
  list is scaled already and the controls are not. }
procedure TControlListRowLayoutTest.TestScalingLaysTheItemOutNoMoreThanNeeded;
var
  c: TShape;
  once: Integer;
begin
  if FForm.Font.PixelsPerInch <> 96 then Ignore('needs a screen of 96 px per inch');
  c := TShape.Create(FForm);
  c.SetBounds(0, 0, 10, 10);
  c.Align := alCustom;
  FList.AddControlToItem(c);
  TTemplateAccess(FList.ItemControls).OnAlignPosition := @CountLayout;
  Paint;
  FLayouts := 0;
  FList.Width := 380;
  once := FLayouts;
  AssertTrue('setup: a new width lays it out', once > 0);
  FLayouts := 0;
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, 96, 144, 0, 0);
  { For the scaled item, for the size it has with the list's borders, and for the font. }
  AssertTrue(Format('%d layouts, %d for a new width', [FLayouts, once]), FLayouts <= 3 * once);
end;

{ Red when what is kept of a row outlives the data it was filled from: UpdateItem, Invalidate, a
  painting without the cache and a row that scrolls back in all fill it again. }
procedure TControlListRowLayoutTest.TestWhatIsKeptGoesWithTheRowsPicture;
begin
  FList.OnBeforeDrawItem := @HideOnOddOrFlipped;
  Paint;
  AssertTrue('setup', At(4, 30) = FImage);
  FFlip := True;
  FList.UpdateItem(4);
  AssertTrue('UpdateItem: row 4 lost its image', At(4, 30) = FText);
  AssertTrue('the row beside it is as it was painted', At(2, 30) = FImage);
  FList.Invalidate;
  AssertTrue('Invalidate: row 2 too', At(2, 30) = FText);
  AssertTrue('and row 3 got it', At(3, 30) = FImage);
  Paint;
  FList.ScrollPos := 50 * 40;
  Paint;
  FFlip := False;
  FList.ScrollPos := 0;
  AssertTrue('scrolled back: filled again', At(2, 30) = FImage);
  Paint;
  FList.ScrollPos := 50 * 40;
  AssertTrue('and down again: row 42 was painted without its image', At(42, 30) = FImage);
  FList.ScrollPos := 0;
  FList.RowCache := False;
  Paint;
  FFlip := True;
  Paint;
  AssertTrue('without the cache: as painted last', At(2, 30) = FText);
  AssertFalse('hidden there', FList.IsControlVisible(2, FImage));
end;

{ Red when a row is looked up in the layout of another of its states: this one drops the image
  while it is selected. }
procedure TControlListRowLayoutTest.TestTheSelectedRowHasItsOwnLayout;
var
  r: TRect;
begin
  FList.OnBeforeDrawItem := @HideWhenSelected;
  FButton := TTyControlListButton.Create(FForm);
  FButton.Width := 70;
  FButton.Align := alLeft;
  FButton.OnMouseDown := @NotePress;
  FButton.OnMouseUp := @NoteRelease;
  FList.AddControlToItem(FButton);
  FButton.Left := 60;
  Paint;
  FList.ItemIndex := 4;
  Paint;
  AssertTrue('selected: the button is first', At(4, 10) = FButton);
  AssertTrue('the others show the image', At(2, 10) = FImage);
  FList.ItemIndex := 3;
  AssertTrue('no longer selected', At(4, 10) = FImage);
  AssertTrue('selected now', At(3, 10) = FButton);
  Paint;
  { The press selects row 2 before the button hears of it: it was pressed where it was. }
  r := FList.ItemRect(2);
  TRowList(FList).Press(r.Left + 75, r.Top + 25);
  AssertEquals('selected by the press', 2, FList.ItemIndex);
  AssertEquals('pressed 15 into the button', 15, FPressed);
  AssertEquals('released where it is now', 75, FReleased);
end;

{ Red when a control that left the item and came back is looked up where it used to be. }
procedure TControlListRowLayoutTest.TestAControlThatComesBackElsewhere;
begin
  Paint;
  FList.OnBeforeDrawItem := nil;
  FImage.Parent := nil;
  FImage.Align := alNone;
  FImage.Visible := True;
  FImage.SetBounds(300, 0, 20, 50);
  FList.AddControlToItem(FImage);
  FImage.BringToFront;
  AssertTrue('at its new place', At(4, 310) = FImage);
  AssertTrue('not at the old one', At(4, 30) = FText);
end;

{ Red when a list whose rows are all laid out alike paints rows to answer a question, although a
  control asks for a layout each time it is filled (LCL's TLabel does for every caption). }
procedure TControlListRowLayoutTest.TestRowsLaidOutAlikeAreNotPaintedForAnAnswer;
var
  i: Integer;
begin
  FLabel := TLabel.Create(FForm);
  FLabel.AutoSize := False;
  FLabel.SetBounds(200, 0, 50, 50);
  FList.AddControlToItem(FLabel);
  FLabel.BringToFront;
  FList.OnBeforeDrawItem := @FillLabel;
  Paint;
  FList.Invalidate;
  FPainted := 0;
  for i := 0 to 5 do AssertTrue('found', At(i, 210) = FLabel);
  AssertEquals('nothing painted for it', 0, FPainted);
  { Shown in some rows only, but always at the same place: that is a difference too. }
  FList.OnBeforeDrawItem := @ShowLabelOnOdd;
  Paint;
  AssertTrue('shown in row 3', At(3, 210) = FLabel);
  AssertTrue('not in row 4', At(4, 210) = FText);
end;

{ The same place in every row but another width. }
procedure TControlListRowLayoutTest.TestAControlOfAnotherWidthInEachRow;
begin
  FImage.Align := alNone;
  FImage.BringToFront;
  FList.OnBeforeDrawItem := @WidthByIndex;
  Paint;
  AssertTrue('row 1: 20 wide', At(1, 25) = FText);
  AssertTrue('row 5: 60 wide', At(5, 55) = FImage);
  AssertTrue('row 2: 30 wide', At(2, 25) = FImage);
  AssertTrue('and no more', At(2, 35) = FText);
end;

{ Red when a question a handler asks while a row is painted paints another row in the middle of
  it, or is answered from an older painting of the row at hand. }
procedure TControlListRowLayoutTest.TestAHandlerMayAskWhileARowIsPainted;
var
  i: Integer;
begin
  FList.RowCache := False;
  FList.OnBeforeDrawItem := @AskWhilePainting;
  Paint;
  CheckRows('first', 0, 5);
  FFlip := True;
  FPainted := 0;
  Paint;
  AssertEquals('each row once', 6, FPainted);
  for i := 0 to 5 do
    AssertEquals(Format('row %d: what it was just given', [i]), Odd(i), FAnswers[i]);
end;

procedure TControlListRowLayoutTest.HideOnOddOrFlipped(Sender: TObject; ACanvas: TCanvas;
  Index: Integer; ARect: TRect; AState: TOwnerDrawState);
begin
  FImage.Visible := Odd(Index) = FFlip;
end;

procedure TControlListRowLayoutTest.HideWhenSelected(Sender: TObject; ACanvas: TCanvas;
  Index: Integer; ARect: TRect; AState: TOwnerDrawState);
begin
  FImage.Visible := not (odSelected in AState);
end;

procedure TControlListRowLayoutTest.FillLabel(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
begin
  FLabel.Caption := IntToStr(Index);
end;

procedure TControlListRowLayoutTest.ShowLabelOnOdd(Sender: TObject; ACanvas: TCanvas;
  Index: Integer; ARect: TRect; AState: TOwnerDrawState);
begin
  FLabel.Visible := Odd(Index);
end;

procedure TControlListRowLayoutTest.WidthByIndex(Sender: TObject; ACanvas: TCanvas;
  Index: Integer; ARect: TRect; AState: TOwnerDrawState);
begin
  FImage.Width := 10 + 10 * Index;
end;

procedure TControlListRowLayoutTest.AskWhilePainting(Sender: TObject; ACanvas: TCanvas;
  Index: Integer; ARect: TRect; AState: TOwnerDrawState);
begin
  HideOnOddOrFlipped(Sender, ACanvas, Index, ARect, AState);
  FAnswers[Index] := FList.IsControlVisible(Index, FImage);
  if Index < 5 then At(Index + 1, 30);
end;

procedure TControlListRowLayoutTest.NoteRelease(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  FReleased := X;
end;

{ TControlListRowsApartTest }

const
  CSides: array[0..3] of TAlign = (alTop, alBottom, alLeft, alRight);
  CSideNames: array[0..3] of string = ('alTop', 'alBottom', 'alLeft', 'alRight');

type
  { Knows its size and says when it is another one, but does not ask for a layout then. }
  TSelfSized = class(TShape)
  private
    FWanted: Integer;
    procedure SetWanted(AValue: Integer);
  protected
    procedure CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
      WithThemeSpace: Boolean); override;
  public
    property Wanted: Integer read FWanted write SetWanted;
  end;

procedure TSelfSized.SetWanted(AValue: Integer);
begin
  FWanted := AValue;
  InvalidatePreferredSize;
end;

procedure TSelfSized.CalculatePreferredSize(var PreferredWidth, PreferredHeight: Integer;
  WithThemeSpace: Boolean);
begin
  PreferredWidth := Wanted;
  PreferredHeight := 20;
end;

procedure TControlListRowsApartTest.SetUp;
begin
  FForm := THostForm.CreateNew(nil);
  NewList;
end;

procedure TControlListRowsApartTest.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TControlListRowsApartTest.NewList;
var
  i: Integer;
begin
  FreeAndNil(FList);
  FList := TRowList.Create(FForm);
  FList.Parent := FForm;
  FList.SetBounds(0, 0, 300, 600);
  FList.ItemHeight := 100;
  FList.ItemCount := 6;
  FList.OnBeforeDrawItem := @Fill;
  FList.OnAfterDrawItem := @Note;
  FMode := '';
  FHide := -1;
  FBad := '';
  FReads := '';
  FCount := 0;
  FMoveX := 0;
  FPainted := 0;
  FUpright := False;
  FWraps := False;
  for i := 0 to High(FSeen) do FSeen[i] := '';
  for i := 0 to High(FC) do FC[i] := nil;
end;

function TControlListRowsApartTest.AddLabel(ALeft, ATop, AWidth, AHeight: Integer): TTyLabel;
begin
  Result := TTyLabel.Create(FList);
  Result.AutoSize := False;
  Result.Font.Size := 9;
  Result.Caption := 'x';
  Result.SetBounds(ALeft, ATop, AWidth, AHeight);
  FList.AddControlToItem(Result);
  Take(Result);
end;

function TControlListRowsApartTest.AddShape(ALeft, ATop, AWidth, AHeight: Integer): TShape;
begin
  Result := TShape.Create(FList);
  Result.SetBounds(ALeft, ATop, AWidth, AHeight);
  FList.AddControlToItem(Result);
  Take(Result);
end;

procedure TControlListRowsApartTest.Take(AControl: TControl);
begin
  FC[FCount] := AControl;
  Inc(FCount);
end;

procedure TControlListRowsApartTest.Fill(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
var
  i: Integer;
begin
  if FHide >= 0 then FC[FHide].Visible := not Odd(Index);
  if FMode = 'lines' then
    for i := 0 to FCount - 1 do
      if FC[i] is TTyLabel then
        if (Index = 2) and (i = 0) then
          TTyLabel(FC[i]).Caption := 'a'#10'b'#10'c'
        else
          TTyLabel(FC[i]).Caption := 'x';
  if (FMode = 'lines and width') or (FMode = 'width and lines') then
  begin
    if FMode = 'width and lines' then FC[0].Width := 60 + Index;
    if Index = 2 then
      TTyLabel(FC[0]).Caption := 'a'#10'b'#10'c'
    else
      TTyLabel(FC[0]).Caption := 'x';
    if FMode = 'lines and width' then FC[0].Width := 60 + Index;
  end;
  if FMode = 'font' then
    if Index = 2 then TTyLabel(FC[0]).Font.Size := 30 else TTyLabel(FC[0]).Font.Size := 9;
  if FMode = 'least width' then
    if Index = 2 then FC[0].Constraints.MinWidth := 250 else FC[0].Constraints.MinWidth := 0;
  if FMode = 'template' then
    if FList.ItemControls.Width = 0 then Fail('the template has a size');
  if FMode = 'bar' then
    if Index = 1 then FC[0].Width := 20 else FC[0].Width := 60;
  if FMode = 'place' then
    if Index = 1 then FC[0].Left := 100 else FC[0].Left := 10;
  if (FMode = 'once') and (Index = 0) and (FReads = '') then
  begin
    FC[0].Width := 33;
    FC[1].Visible := False;
    TTyLabel(FC[2]).Caption := 'set once';
    FReads := 'done';
  end;
  if FMode = 'long' then
    if Index = 1 then
      TTyLabel(FC[0]).Caption := 'much longer than the other'
    else
      TTyLabel(FC[0]).Caption := 'x';
  if FMode = 'beside' then
    if Index = 1 then FC[0].Width := 20 else FC[0].Width := 200;
  if (FMode = 'beside, and its top') or (FMode = 'below, and its left') then
    FReads := FReads + Format('%dx%d;', [FC[1].Width, FC[1].Height]);
  if FMode = 'beside, and its top' then
  begin
    if Index = 1 then FC[0].Width := 20 else FC[0].Width := 200;
    FC[1].Top := 10 + Index;
  end;
  if FMode = 'below, and its left' then
  begin
    if Index = 1 then FC[0].Height := 20 else FC[0].Height := 60;
    FC[1].Left := 10 + Index;
  end;
  if FMode = 'place down' then
    if Index = 1 then FC[0].Top := 50 else FC[0].Top := 10;
  if FMode = 'wanted' then TSelfSized(FC[0]).Wanted := 20 + 5 * Index;
  if FMode = 'other side' then
  begin
    FC[0].Height := 20 + Index;
    FC[1].Width := 20 + Index;
  end;
  if FMode = 'sizes' then
    FC[0].SetBounds(FC[0].Left, FC[0].Top, 30 + 4 * Index, 20 + 2 * Index);
  if (FMode = 'count') and (Index = 1) then FList.ItemCount := 2;
  if FMode = 'reads the first' then
    FReads := FReads + Format('%d,%d ', [FC[0].Left, FC[0].Height]);
  if FMode = 'reads' then
    FReads := FReads + Format('%d:%d ', [Index, FC[FCount - 1].Width]);
end;

procedure TControlListRowsApartTest.Note(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
var
  i, w, h: Integer;
  s: string;
begin
  Inc(FPainted);
  s := '';
  for i := 0 to FCount - 1 do
    if FC[i].Visible then
      s := s + Format('%d: %d,%d %dx%d  ', [i, FC[i].Left, FC[i].Top, FC[i].Width,
        FC[i].Height])
    else
      s := s + Format('%d: hidden  ', [i]);
  if FWraps and (FBad = '') then
  begin
    TTyLabel(FC[1]).MeasureCaption(FC[1].Font.PixelsPerInch, FC[1].Width, w, h);
    if FC[1].Height <> h then
      FBad := Format('row %d: %d high, the lines take %d', [Index, FC[1].Height, h]);
  end;
  if FUpright and (FC[0].Left >= FC[1].Left) and (FC[0].Top >= FC[1].Top) and (FBad = '') then
    FBad := Format('row %d changed them: %s', [Index, s]);
  if FSeen[Index] = '' then
    FSeen[Index] := s
  else if (FSeen[Index] <> s) and (FBad = '') then
    FBad := Format('row %d was  %s now  %s', [Index, FSeen[Index], s]);
end;

{ Every row by itself from the last to the first, in another order, and all together: FBad says
  which one came out in another way than before. }
procedure TControlListRowsApartTest.PaintInManyOrders;
const
  COrder: array[0..7] of Integer = (0, 2, 0, 3, 1, 2, 5, 0);
var
  i: Integer;
begin
  PaintOnce(FList);
  for i := 5 downto 0 do
  begin
    FList.UpdateItem(i);
    PaintOnce(FList);
  end;
  for i in COrder do
  begin
    FList.UpdateItem(i);
    PaintOnce(FList);
  end;
  FList.Invalidate;
  PaintOnce(FList);
  { and after the item had another size for a while }
  FList.Width := 260;
  FList.OnAfterDrawItem := nil;
  PaintOnce(FList);
  FList.OnAfterDrawItem := @Note;
  FList.Width := 300;
  FList.Invalidate;
  PaintOnce(FList);
end;

function TControlListRowsApartTest.At(AIndex, AX: Integer): TControl;
var
  r: TRect;
begin
  r := FList.ItemRect(AIndex);
  Result := FList.ItemControlAtPos(AIndex, r.Left + AX, r.Top + 5);
end;

procedure TControlListRowsApartTest.NoteMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
begin
  FMoveX := X;
end;

{ Red when a row with a taller label moves or stretches what the rows painted after it show. A
  label takes the height its text needs, and nothing gives that back: not a caption of one line,
  not a smaller font. }
procedure TControlListRowsApartTest.TestATallRowLeavesTheOthersAlone;
const
  CModes: array[0..3] of string = ('lines', 'font', 'lines and width', 'width and lines');
  CWhere: array[0..4] of string = ('free', 'at the bottom', 'alTop', 'alBottom', 'both sides');
var
  m, k, auto: Integer;
  lbl: TTyLabel;
  what: string;
begin
  for auto := 0 to 1 do
    for m := 0 to High(CModes) do
      for k := 0 to High(CWhere) do
      begin
        NewList;
        what := Format('%s, %s, auto-sized control %d: ', [CModes[m], CWhere[k], auto]);
        lbl := AddLabel(4, 20, 100, 30);
        case k of
          1: lbl.Anchors := [akLeft, akBottom];
          2: lbl.Align := alTop;
          3: lbl.Align := alBottom;
          4: lbl.Anchors := [akLeft, akTop, akBottom];
        end;
        if k in [2, 3] then
        begin
          AddLabel(0, 60, 100, 20).Align := lbl.Align;
          AddShape(0, 0, 10, 10).Align := alClient;
        end;
        if auto = 1 then AddLabel(150, 0, 20, 20).AutoSize := True;
        FMode := CModes[m];
        PaintInManyOrders;
        AssertEquals(what, '', FBad);
        AssertTrue(what + 'setup: row 2 is another one', (k = 4) or (FSeen[2] <> FSeen[3]));
        if (k = 0) and (auto = 0) and (m = 0) then
          AssertEquals(what + 'as it was placed', '0: 4,20 100x30  ', FSeen[0]);
        if (k = 1) and (auto = 0) and (m = 0) then
          AssertEquals(what + 'as it was placed', '0: 4,20 100x30  ', FSeen[3]);
      end;
end;

{ Red when a control some rows hide changes places with another: LCL orders aligned controls by
  where they are at the moment. }
procedure TControlListRowsApartTest.TestAlignedControlsKeepTheirOrder;
var
  a, n, h, i: Integer;
  what: string;
begin
  for a := 0 to High(CSides) do
    for n := 2 to 3 do
      for h := 0 to n - 1 do
      begin
        NewList;
        for i := 0 to n - 1 do
          AddShape(20 + i * 30, 10 + i * 20, 30, 20).Align := CSides[a];
        AddShape(0, 0, 10, 10).Align := alClient;
        FHide := h;
        what := Format('%s, %d controls, %d hides', [CSideNames[a], n, h]);
        PaintInManyOrders;
        AssertEquals(what, '', FBad);
        { In the order they were put there, as on a panel. }
        for i := 1 to n - 1 do
        begin
          FC[h].Visible := True;
          if CSides[a] in [alLeft, alRight] then
            AssertTrue(what + ': from left to right', FC[i - 1].Left < FC[i].Left)
          else
            AssertTrue(what + ': from top to bottom', FC[i - 1].Top < FC[i].Top);
        end;
      end;
end;

{ Red when the list lays the item out between two controls that code adds, and the second is
  put beside the place the first was moved to instead of the one it was given. }
procedure TControlListRowsApartTest.TestControlsAddedOneByOneComeInTheirOrder;
var
  a, way: Integer;
  first, second: TShape;
  what: string;
begin
  for a := 0 to High(CSides) do
    for way := 0 to 4 do
    begin
      NewList;
      what := Format('%s, way %d', [CSideNames[a], way]);
      first := AddShape(150, 30, 50, 25);
      first.Align := CSides[a];
      case way of
        1: FList.ItemHeight := 90;                     { the item gets another size }
        2: begin
             FList.ItemControls;                       { reading it moves nothing }
             AssertEquals(what + ': where it was put', 150, first.Left);
             AssertEquals(what + ': where it was put', 30, first.Top);
           end;
        3: begin FList.ItemHeight := 90; first.Width := 40; first.Height := 20; end;
        4: begin first.Align := alNone; first.SetBounds(150, 30, 50, 25);
             FList.ItemWidth := 280; first.Align := CSides[a]; end;
      end;
      second := TShape.Create(FList);
      second.SetBounds(210, 60, 50, 25);
      second.Align := CSides[a];
      second.Parent := FList.ItemControls;
      Take(second);
      PaintOnce(FList);
      if CSides[a] in [alLeft, alRight] then
        AssertTrue(what + ': the first is on the left', first.Left < second.Left)
      else
        AssertTrue(what + ': the first is on top', first.Top < second.Top);
    end;
end;

{ Red when controls that were given no place at all, or are hidden at rest, come in another order
  than on a panel that shows them all. }
procedure TControlListRowsApartTest.TestTheOrderIsThatOfAPanel;
var
  host: TPanel;
  a, i, how, hidden: Integer;
  onPanel: string;
  c: TShape;

  procedure Put(AParent: TWinControl);
  var
    k: Integer;
  begin
    for k := 0 to 2 do
    begin
      c := TShape.Create(FList);
      c.Tag := k;
      c.Parent := AParent;
      if how = 1 then c.SetBounds(100 - 40 * k, 60 - 25 * k, 30, 20) else c.SetBounds(0, 0, 30, 20);
      c.Align := CSides[a];
    end;
    if how = 2 then AParent.Controls[0].SetBounds(0, 0, 31, 21);
  end;

  { Row 0 shows one of them, row 1 the other two, and the last one all. }
  procedure HideAtRest;
  var
    k: Integer;
  begin
    for k := 0 to 2 do
    begin
      Take(FList.ItemControls.Controls[k]);
      FC[k].Visible := (hidden shr k) and 1 = 0;
    end;
    FList.ItemCount := 3;
    FList.OnBeforeDrawItem := @ShowInParts;
    FList.OnAfterDrawItem := @ReadTheOrder;
  end;

begin
  for a := 0 to High(CSides) do
    for how := 0 to 2 do
      for hidden := 0 to 7 do
      begin
        NewList;
        host := TPanel.Create(nil);
        try
          host.BevelOuter := bvNone;
          host.SetBounds(0, 0, 300, 100);
          Put(host);
          host.ParentWindow := FForm.Handle;
          host.HandleNeeded;
          host.AdjustSize;
          onPanel := OrderIn(host);
        finally
          host.Free;
        end;
        Put(FList.ItemControls);
        HideAtRest;
        AssertEquals('setup: three on the panel', 3, Length(onPanel));
        for i := 1 to 3 do
        begin
          FReads := '';
          FList.Invalidate;
          PaintOnce(FList);
          AssertEquals(Format('%s, way %d, hidden %d, painting %d', [CSideNames[a], how, hidden,
            i]), onPanel, FReads);
        end;
      end;
end;

{ Red when an aligned control that code puts somewhere else stays in its old turn. }
procedure TControlListRowsApartTest.TestCodeMayChangeTheOrder;
begin
  AddShape(10, 0, 30, 20).Align := alLeft;
  AddShape(50, 0, 30, 20).Align := alLeft;
  AddShape(90, 0, 30, 20).Align := alLeft;
  PaintOnce(FList);
  AssertEquals('setup', 60, FC[2].Left);
  FC[2].Left := -1;
  PaintOnce(FList);
  AssertEquals('first now', 0, FC[2].Left);
  AssertEquals('then the others', 30, FC[0].Left);
  AssertEquals('as they were', 60, FC[1].Left);
  FC[0].Align := alRight;
  PaintOnce(FList);
  AssertEquals('another side', 30, FC[1].Left);
  { Taken out, and put in again before the others. }
  FC[1].Parent := nil;
  FCount := 1;
  PaintOnce(FList);
  FC[1].Left := -5;
  FList.AddControlToItem(FC[1]);
  PaintOnce(FList);
  AssertEquals('it has a new turn', 0, FC[1].Left);
  AssertEquals('and the other one is second', 30, FC[2].Left);
end;

{ Red when a handler that reads the size of the template after it hid a control keeps the list
  from seeing that its rows differ: the hidden button could be clicked. }
procedure TControlListRowsApartTest.TestAHandlerMayReadTheTemplate;
var
  b: TControl;
begin
  b := AddShape(60, 0, 50, 20);
  FHide := 0;
  FMode := 'template';
  PaintOnce(FList);
  AssertTrue('row 2 shows it', At(2, 65) = b);
  AssertNull('row 3 hides it', At(3, 65));
  AssertFalse('hidden there', FList.IsControlVisible(3, b));
  PaintInManyOrders;
  AssertEquals('the rows', '', FBad);
end;

{ Red when a bound a handler sets is lost on the row that gets the value the control had before,
  or one it sets in one row only does not stay. }
procedure TControlListRowsApartTest.TestWhatAHandlerSetsIsKept;
var
  i: Integer;
begin
  AddShape(10, 0, 60, 20);
  FMode := 'bar';
  PaintInManyOrders;
  AssertEquals('a width per row', '', FBad);
  AssertEquals('row 1', '0: 10,0 20x20  ', FSeen[1]);
  AssertEquals('row 2', '0: 10,0 60x20  ', FSeen[2]);
  NewList;
  AddShape(10, 0, 60, 20);
  FMode := 'place';
  PaintInManyOrders;
  AssertEquals('a place per row', '', FBad);
  AssertEquals('row 1', '0: 100,0 60x20  ', FSeen[1]);
  AssertEquals('row 2', '0: 10,0 60x20  ', FSeen[2]);
  { Set in the first row of the first painting, and never again. }
  NewList;
  AddShape(10, 0, 60, 20);
  AddShape(100, 0, 60, 20);
  AddLabel(200, 0, 60, 30);
  FMode := 'once';
  PaintInManyOrders;
  AssertEquals('once', '', FBad);
  for i := 0 to 5 do
    AssertEquals(Format('row %d', [i]), '0: 10,0 33x20  1: hidden  2: 200,0 60x30  ', FSeen[i]);
  AssertEquals('the caption too', 'set once', TTyLabel(FC[2]).Caption);
end;

{ Red when a handler that measures by the item's controls finds the layout of whatever row was
  painted last. The text is as wide as the image leaves it, and the odd rows hide the image. }
procedure TControlListRowsApartTest.TestAHandlerReadsTheSameItemInEveryRow;
var
  all, one: string;
  i: Integer;
begin
  AddShape(0, 0, 60, 20).Align := alLeft;
  AddShape(60, 0, 100, 20).Align := alClient;
  FHide := 0;
  FMode := 'reads';
  PaintOnce(FList);
  all := FReads;
  one := Copy(all, 3, Pos(' ', all) - 3);
  for i := 1 to 5 do
    AssertTrue(Format('row %d finds what row 0 did: %s', [i, all]),
      Pos(IntToStr(i) + ':' + one + ' ', all) > 0);
  FReads := '';
  FList.UpdateItem(0);
  PaintOnce(FList);
  AssertEquals('painted again', '0:' + one + ' ', FReads);
  { A new size after a row that hides the image. }
  FList.Width := 280;
  FList.Width := 300;
  FReads := '';
  FList.Invalidate;
  PaintOnce(FList);
  AssertEquals('after another size', all, FReads);
end;

{ Red when the height one row's text needed is scaled with the form and stays. }
procedure TControlListRowsApartTest.TestATallRowIsNotScaledIntoTheItem;
const
  CHeld: array[0..3] of TAnchors = ([akLeft, akTop], [akLeft, akBottom],
    [akLeft, akTop, akBottom], [akLeft, akTop, akRight, akBottom]);
var
  i, k, turn: Integer;
  before: array[0..5] of string;
begin
  if FForm.Font.PixelsPerInch <> 96 then Ignore('needs a screen of 96 px per inch');
  for k := 0 to High(CHeld) do
  begin
    NewList;
    AddLabel(4, 20, 100, 30).Anchors := CHeld[k];
    FMode := 'lines';
    PaintOnce(FList);
    FList.UpdateItem(2);
    PaintOnce(FList);   { the tall row last }
    AssertTrue('setup: it is higher', FC[0].Height > 30);
    for i := 0 to 5 do before[i] := FSeen[i];
    for turn := 1 to 2 do
    begin
      Rescale(96, 192);
      for i := 0 to 5 do FSeen[i] := '';
      FBad := '';
      FList.ScrollPos := 0;
      PaintOnce(FList);
      AssertEquals(Format('200%%, anchors %d, turn %d', [k, turn]), '0: 8,40 200x60  ', FSeen[0]);
      Rescale(192, 96);
      for i := 0 to 5 do FSeen[i] := before[i];
      FBad := '';
      PaintOnce(FList);
      AssertEquals(Format('and back, anchors %d, turn %d', [k, turn]), '', FBad);
    end;
  end;
  { And one that row 2 makes wider than the item leaves it. }
  NewList;
  AddShape(4, 20, 100, 30).Anchors := [akLeft, akTop, akRight];
  FMode := 'least width';
  PaintOnce(FList);
  FList.UpdateItem(2);
  PaintOnce(FList);
  AssertEquals('setup: row 2 is wider', '0: 4,20 250x30  ', FSeen[2]);
  for turn := 1 to 2 do
  begin
    Rescale(96, 192);
    FSeen[0] := '';
    FList.ScrollPos := 0;
    PaintOnce(FList);
    AssertEquals(Format('200%%, wider, turn %d', [turn]), '0: 8,40 200x60  ', FSeen[0]);
    Rescale(192, 96);
    FSeen[0] := '';
    PaintOnce(FList);
    AssertEquals(Format('and back, wider, turn %d', [turn]), '0: 4,20 100x30  ', FSeen[0]);
  end;
end;

{ Red when each question about a row that is not painted keeps a picture, or its places: asked
  row after row, a long list ran out of what Windows gives a program. }
procedure TControlListRowsApartTest.TestQuestionsKeepNothing;
var
  i: Integer;
  used: PtrUInt;
begin
  AddShape(60, 0, 50, 20);
  FHide := 0;
  FList.ItemCount := 5000;
  FList.Height := 300;
  FList.OnAfterDrawItem := nil;
  PaintOnce(FList);
  for i := 0 to 99 do At(i, 65);
  AssertTrue(Format('a screenful of pictures and one: %d', [FList.KeptRowCount]),
    FList.KeptRowCount <= 5);
  used := GetFPCHeapStatus.CurrHeapUsed;
  for i := 100 to 3099 do
    AssertEquals(Format('row %d', [i]), not Odd(i), FList.IsControlVisible(i, FC[0]));
  AssertTrue('no more pictures', FList.KeptRowCount <= 5);
  AssertTrue(Format('no more memory: %d bytes', [Int64(GetFPCHeapStatus.CurrHeapUsed) - used]),
    Int64(GetFPCHeapStatus.CurrHeapUsed) - Int64(used) < 100000);
end;

{ Red when a move of the pointer reaches the button in the coordinates of another row. }
procedure TControlListRowsApartTest.TestAMoveReachesTheButtonAtItsPlaceInTheRow;
var
  b: TTyControlListButton;
  r: TRect;
begin
  AddShape(0, 0, 90, 20).Align := alLeft;
  b := TTyControlListButton.Create(FList);
  b.SetBounds(90, 0, 50, 20);
  b.Align := alLeft;
  b.OnMouseMove := @NoteMove;
  FList.AddControlToItem(b);
  Take(b);
  FHide := 0;
  PaintOnce(FList);
  r := FList.ItemRect(1);
  FList.MoveTo(r.Left + 5, r.Top + 5);
  AssertEquals('row 1, where it is first', 5, FMoveX);
  r := FList.ItemRect(2);
  FList.MoveTo(r.Left + 95, r.Top + 5);
  AssertEquals('row 2, behind the image', 5, FMoveX);
end;

{ Red when the answer for a row that has to be painted again is that of the row painted last. }
procedure TControlListRowsApartTest.TestARowToBePaintedAgainAnswersForItself;
var
  i: Integer;
begin
  AddShape(60, 0, 50, 20);
  FHide := 0;
  PaintOnce(FList);
  FList.UpdateItem(2);
  FList.UpdateItem(3);
  AssertTrue('row 2 shows it', FList.IsControlVisible(2, FC[0]));
  AssertFalse('row 3 does not', FList.IsControlVisible(3, FC[0]));
  FList.Invalidate;
  for i := 0 to 5 do
    AssertEquals(Format('row %d', [i]), not Odd(i), FList.IsControlVisible(i, FC[0]));
end;

{ Red when what OnAfterDrawItem sets is taken for a part of the row's layout and put back. }
procedure TControlListRowsApartTest.TestWhatIsSetAfterARowIsKept;
begin
  AddShape(10, 0, 60, 20);
  FList.OnAfterDrawItem := @SetAfter;
  PaintOnce(FList);
  AssertEquals('set by the last row', 45, FC[0].Width);
  FList.OnAfterDrawItem := @Note;
  FList.Invalidate;
  PaintOnce(FList);
  AssertEquals('and there in the first', '0: 10,0 45x20  ', FSeen[0]);
end;

{ Red when a label that wraps keeps the height of the width it had before the item changed. }
procedure TControlListRowsApartTest.TestAWrappingLabelIsAsHighAsItsWidthMakesIt;
var
  lbl: TTyLabel;
  wide: Integer;

  procedure Check(const AWhat: string);
  var
    w, h: Integer;
  begin
    lbl.MeasureCaption(lbl.Font.PixelsPerInch, lbl.Width, w, h);
    AssertEquals(AWhat, h, lbl.Height);
  end;

begin
  lbl := AddLabel(10, 0, 260, 20);
  lbl.Anchors := [akLeft, akTop, akRight];
  lbl.WordWrap := True;
  lbl.Caption := 'A caption that takes one line in a wide item and several in a narrow one';
  lbl.AutoSize := True;
  FList.Width := 600;
  PaintOnce(FList);
  Check('wide');
  wide := lbl.Height;
  FList.Width := 180;
  PaintOnce(FList);
  Check('narrow, at the first painting');
  AssertTrue('which takes more lines', lbl.Height > wide);
  FList.Width := 600;
  PaintOnce(FList);
  Check('wide again');
end;

{ Red when a layout that was made before the first painting decides the order: scaled, the places
  of that layout are the ones LCL notes. }
procedure TControlListRowsApartTest.TestScaledBeforeTheFirstPainting;
var
  a: Integer;
  second: TShape;
begin
  if FForm.Font.PixelsPerInch <> 96 then Ignore('needs a screen of 96 px per inch');
  for a := 0 to High(CSides) do
  begin
    NewList;
    AddShape(150, 30, 50, 25).Align := CSides[a];
    FList.ItemHeight := 90;
    second := TShape.Create(FList);
    second.SetBounds(210, 60, 50, 25);
    second.Align := CSides[a];
    second.Parent := FList.ItemControls;
    Take(second);
    FForm.AutoAdjustLayout(lapAutoAdjustForDPI, 96, 192, 0, 0);
    PaintOnce(FList);
    if CSides[a] in [alLeft, alRight] then
    begin
      AssertTrue(CSideNames[a] + ': the first is on the left', FC[0].Left < second.Left);
      AssertEquals(CSideNames[a] + ': scaled', 100, FC[0].Width);
    end
    else
    begin
      AssertTrue(CSideNames[a] + ': the first is on top', FC[0].Top < second.Top);
      AssertEquals(CSideNames[a] + ': scaled', 50, FC[0].Height);
    end;
    FForm.AutoAdjustLayout(lapAutoAdjustForDPI, 192, 96, 0, 0);
  end;
end;

{ Red when a form that is written after a tall row was painted keeps that row's height. }
procedure TControlListRowsApartTest.TestATallRowIsNotWrittenIntoTheForm;
var
  k: Integer;
begin
  for k := 0 to 1 do
  begin
    NewList;
    AddLabel(4, 20, 100, 30).Name := 'Tall';
    { Made in the item of now, which has the height of the designed one. }
    if k = 1 then FC[0].Anchors := [akLeft, akTop, akBottom];
    FMode := 'lines';
    PaintOnce(FList);
    FList.UpdateItem(2);
    PaintOnce(FList);
    AssertTrue('setup: it is higher', FC[0].Height > 30);
    AssertEquals(Format('as high as it was made, %d', [k]), '30', Written('Tall', 'Height'));
  end;
  { One that ends at another control is as wide as it is laid out. }
  NewList;
  AddShape(10, 0, 20, 20).Name := 'Upto';
  AddShape(200, 0, 50, 20);
  FC[0].AnchorSideRight.Control := FC[1];
  FC[0].Anchors := [akLeft, akTop, akRight];
  PaintOnce(FList);
  AssertEquals('setup: up to the other one', 190, FC[0].Width);
  AssertEquals('as wide as it is laid out', '190', Written('Upto', 'Width'));
end;

{ Red when a control the application hides for good, outside the rows, is taken for one the last
  row hid: a handler that reads the item then finds it as if the control were there. }
procedure TControlListRowsApartTest.TestAControlHiddenOutsideTheRows;
begin
  AddShape(0, 0, 60, 20).Align := alLeft;
  AddShape(60, 0, 100, 20).Align := alClient;
  FMode := 'reads';
  PaintOnce(FList);
  AssertEquals('setup: beside the image', '0:226 1:226 2:226 3:226 4:226 5:226 ', FReads);
  FC[0].Visible := False;
  FReads := '';
  FList.Invalidate;
  PaintOnce(FList);
  AssertEquals('all of it now', '0:286 1:286 2:286 3:286 4:286 5:286 ', FReads);
  FC[0].Visible := True;
  FReads := '';
  FList.Invalidate;
  PaintOnce(FList);
  AssertEquals('and back', '0:226 1:226 2:226 3:226 4:226 5:226 ', FReads);
end;

{ Red when the item changes its size while a row is painted and the row goes on in half the one
  and half the other; or when a question asked right after is answered with the old size. }
procedure TControlListRowsApartTest.TestTheItemMayChangeWhileARowIsPainted;
var
  before, after: Integer;
begin
  AddShape(200, 0, 50, 20).Anchors := [akTop, akRight];
  AddShape(0, 30, 50, 20);
  FHide := 1;
  FList.ItemCount := 20;
  before := FList.ItemControls.Width;
  FMode := 'count';
  PaintOnce(FList);
  AssertEquals('setup: two rows are left', 2, FList.ItemCount);
  AssertEquals('row 1 went on as it began', '0: 200,0 50x20  1: hidden  ', FSeen[1]);
  after := FList.ItemRect(0).Right - FList.ItemRect(0).Left;
  AssertTrue('setup: no scroll bar, a wider item', after > before);
  FMode := '';
  FSeen[0] := '';
  AssertTrue('asked before the next painting', FList.IsControlVisible(0, FC[1]));
  AssertEquals('painted for that at the new size',
    Format('0: %d,0 50x20  1: 0,30 50x20  ', [after - before + 200]), FSeen[0]);
end;

procedure TControlListRowsApartTest.SetAfter(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
begin
  FC[0].Width := 40 + Index;
end;

{ Red when a control that is larger in one row changes places with its neighbour there, or a size
  a row sets decides the order of controls that were given no place: LCL sorts by the far edge
  the controls have at the moment, and by whatever changed last. }
procedure TControlListRowsApartTest.TestAGrowingControlKeepsItsPlace;
const
  CAt: array[0..3] of TRect = ((Left: 10; Top: 10; Right: 40; Bottom: 30),
    (Left: 10; Top: 60; Right: 40; Bottom: 80), (Left: 150; Top: 0; Right: 170; Bottom: 20),
    (Left: 200; Top: 0; Right: 220; Bottom: 20));
var
  i: Integer;
  l: TTyLabel;
begin
  { At the bottom, and row 2 of three lines in the upper one. }
  for i := 0 to 1 do
  begin
    l := AddLabel(CAt[i].Left, CAt[i].Top, 30, 20);
    l.Align := alBottom;
  end;
  FMode := 'lines';
  FUpright := True;
  PaintInManyOrders;
  AssertEquals('alBottom', '', FBad);
  AssertTrue('setup: it is higher than the other', FSeen[2] <> FSeen[3]);
  { At the right, sized by their captions, and a long one in row 1. }
  NewList;
  for i := 2 to 3 do
  begin
    l := AddLabel(CAt[i].Left, CAt[i].Top, 20, 20);
    l.AutoSize := True;
    l.Align := alRight;
  end;
  FMode := 'long';
  FUpright := True;
  PaintInManyOrders;
  AssertEquals('alRight', '', FBad);
  AssertTrue('setup: it is wider than the other', FSeen[1] <> FSeen[3]);
  { Never placed, and the width of the first one is the row's. }
  for i := 0 to High(CSides) do
  begin
    NewList;
    AddShape(0, 0, 30, 20).Align := CSides[i];
    AddShape(0, 0, 30, 20).Align := CSides[i];
    FMode := 'sizes';
    PaintInManyOrders;
    AssertEquals(CSideNames[i], '', FBad);
  end;
end;

{ Red when a control that is added to a list that is on screen does not come where it would on a
  panel that is: beside the others as they stand then. }
procedure TControlListRowsApartTest.TestAControlAddedLater;
var
  host: TPanel;
  a: Integer;
  c: array[0..1] of TShape;

  function Order: string;
  begin
    if CSides[a] in [alLeft, alRight] then
      Result := BoolToStr(c[0].Left < c[1].Left, 'first, second', 'second, first')
    else
      Result := BoolToStr(c[0].Top < c[1].Top, 'first, second', 'second, first');
  end;

  procedure Put(AParent: TWinControl; AIndex: Integer);
  begin
    c[AIndex] := TShape.Create(FList);
    c[AIndex].SetBounds(100 + 60 * AIndex, 20 + 30 * AIndex, 50, 25);
    c[AIndex].Align := CSides[a];
    c[AIndex].Parent := AParent;
  end;

var
  onPanel: string;
begin
  for a := 0 to High(CSides) do
  begin
    NewList;
    FList.OnBeforeDrawItem := nil;
    FList.OnAfterDrawItem := nil;
    host := TPanel.Create(nil);
    try
      host.BevelOuter := bvNone;
      host.SetBounds(0, 0, 286, 100);
      host.ParentWindow := FForm.Handle;
      host.HandleNeeded;
      Put(host, 0);
      host.AdjustSize;
      Put(host, 1);
      host.AdjustSize;
      onPanel := Order;
    finally
      host.Free;
    end;
    Put(FList.ItemControls, 0);
    PaintOnce(FList);
    Put(FList.ItemControls, 1);
    PaintOnce(FList);
    AssertEquals(CSideNames[a], onPanel, Order);
  end;
end;

{ Red when a row sets the height of a control that is stretched over the item, and the item has
  another width than when the control was made: it would get the width of then. }
procedure TControlListRowsApartTest.TestBoundsSetInAnItemOfAnotherSize;
var
  right, across: Integer;

  procedure Check(const AWhat, AWide, AHigh: string);
  begin
    FList.Invalidate;
    FSeen[3] := '';
    PaintOnce(FList);
    AssertEquals(AWhat, AWide + AHigh, FSeen[3]);
  end;

begin
  AddShape(10, 0, 200, 20).Anchors := [akLeft, akTop, akRight];
  AddShape(230, 10, 20, 50).Anchors := [akLeft, akTop, akBottom];
  FMode := 'other side';
  FList.ItemCount := 20;   { a scroll bar at every height below }
  Check('as made', '0: 10,0 200x23  ', '1: 230,10 23x50  ');
  FList.Width := 260;
  FList.ItemHeight := 80;
  Check('narrower and lower', '0: 10,0 160x23  ', '1: 230,10 23x30  ');
  Check('painted again', '0: 10,0 160x23  ', '1: 230,10 23x30  ');
  FList.Width := 340;
  FList.ItemHeight := 95;
  Check('wider and higher', '0: 10,0 240x23  ', '1: 230,10 23x45  ');
  FList.Width := 300;
  FList.ItemHeight := 100;
  Check('as at first', '0: 10,0 200x23  ', '1: 230,10 23x50  ');
  { Made in an item of one size, scaled in one of another, and moved by code after that. }
  if FForm.Font.PixelsPerInch <> 96 then Exit;
  NewList;
  FList.ItemCount := 20;
  AddShape(10, 0, 200, 20).Anchors := [akLeft, akTop, akRight];
  AddShape(230, 10, 20, 50).Anchors := [akLeft, akTop, akBottom];
  right := FC[0].Parent.Width - 210;
  PaintOnce(FList);
  FList.Width := 340;
  FList.ItemHeight := 120;
  PaintOnce(FList);
  Rescale(96, 144);
  FC[0].Top := 6;
  FC[1].Left := 330;
  FSeen[1] := '';
  PaintOnce(FList);
  across := FList.ItemRect(0).Right - FList.ItemRect(0).Left;
  Rescale(144, 96);
  AssertEquals('moved after the form was scaled', Format('0: 15,6 %dx30  1: 330,15 30x105  ',
    [across - 15 - right * 3 div 2]), FSeen[1]);
end;

{ Red when an auto-sized control gets the size of another row because nothing asked for a layout:
  each row that has one is laid out. }
procedure TControlListRowsApartTest.TestAControlThatSizesItselfAndTellsNobody;
var
  c: TSelfSized;
begin
  c := TSelfSized.Create(FList);
  c.Wanted := 20;
  c.SetBounds(10, 0, 20, 20);
  c.AutoSize := True;
  FList.AddControlToItem(c);
  Take(c);
  FMode := 'wanted';
  PaintInManyOrders;
  AssertEquals('row 1', '0: 10,0 25x20  ', FSeen[1]);
  AssertEquals('row 4', '0: 10,0 40x20  ', FSeen[4]);
  AssertEquals('in any order', '', FBad);
end;

{ Red when a label that wraps gets its new width in a row and keeps the height of the old one:
  the width is known only when the item has been laid out. }
procedure TControlListRowsApartTest.TestAWrappingLabelBesideAnImageOfTheRowsWidth;
var
  img: TShape;
  lbl: TTyLabel;
begin
  img := AddShape(0, 0, 200, 20);
  lbl := AddLabel(200, 0, 80, 20);
  lbl.AnchorSideLeft.Control := img;
  lbl.AnchorSideLeft.Side := asrBottom;
  lbl.Anchors := [akLeft, akTop, akRight];
  lbl.WordWrap := True;
  lbl.Caption := 'some words that take one line or several';
  lbl.AutoSize := True;
  FMode := 'beside';
  FWraps := True;
  PaintInManyOrders;
  AssertEquals('as high as the lines, in any order', '', FBad);
  AssertTrue('setup: another width in row 1', FSeen[1] <> FSeen[2]);
end;

{ Red when a question paints a row that is on screen, or that the next painting paints again. }
procedure TControlListRowsApartTest.TestQuestionsUseWhatIsThere;
var
  i, asked: Integer;
begin
  AddShape(60, 0, 50, 15);
  FHide := 0;
  FList.ItemHeight := 20;
  FList.ItemCount := 100;
  PaintOnce(FList);
  { Again: that rows differ is known since row 1. }
  FList.Invalidate;
  FPainted := 0;
  PaintOnce(FList);
  AssertTrue('setup: many rows on screen', FPainted > 25);
  FPainted := 0;
  AssertTrue('one far away', FList.IsControlVisible(90, FC[0]));
  AssertEquals('is painted for that', 1, FPainted);
  for i := 0 to 25 do FList.IsControlVisible(i, FC[0]);
  AssertEquals('those on screen are not', 1, FPainted);
  { Everything is to be painted again, and some rows are asked for before that. }
  FList.Invalidate;
  FPainted := 0;
  for i := 0 to 9 do FList.IsControlVisible(i, FC[0]);
  asked := FPainted;
  AssertEquals('ten for ten questions', 10, asked);
  PaintOnce(FList);
  FList.Invalidate;
  i := FPainted;
  FPainted := 0;
  PaintOnce(FList);
  AssertEquals('and the painting did the others only', FPainted, i);
end;

{ Red when the first row that is painted after the item changed its size hides what the last one
  before hid, and is taken to be laid out for that already. }
procedure TControlListRowsApartTest.TestTheFirstRowAfterAnotherSize;
begin
  AddShape(0, 0, 60, 20).Align := alLeft;
  AddShape(60, 0, 100, 20).Align := alClient;
  FHide := 0;
  PaintOnce(FList);
  AssertEquals('setup: row 5 was the last one', '0: hidden  1: 0,0 286x100  ', FSeen[5]);
  FList.Width := 280;
  FSeen[1] := '';
  AssertFalse('hidden in row 1 as well', FList.IsControlVisible(1, FC[0]));
  AssertEquals('and the other one has its room', '0: hidden  1: 0,0 266x100  ', FSeen[1]);
end;

procedure TControlListRowsApartTest.Rescale(AFrom, ATo: Integer);
begin
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, AFrom, ATo, 0, 0);
end;

function TControlListRowsApartTest.WrittenText: string;
var
  bin: TMemoryStream;
  txt: TStringStream;
begin
  bin := TMemoryStream.Create;
  txt := TStringStream.Create('');
  try
    { The controls belong to the list here, so it is the one that is written. }
    bin.WriteComponent(FList);
    bin.Position := 0;
    ObjectBinaryToText(bin, txt);
    Result := txt.DataString;
  finally
    txt.Free;
    bin.Free;
  end;
end;

function TControlListRowsApartTest.Written(const AName, AProp: string): string;
var
  s: string;
  p: Integer;
begin
  s := WrittenText;
  p := Pos('object ' + AName + ':', s);
  AssertTrue(AName + ' is written', p > 0);
  Delete(s, 1, p);
  p := Pos(' ' + AProp + ' = ', s);
  AssertTrue(AProp + ' is written', p > 0);
  Delete(s, 1, p + Length(AProp) + 3);
  Result := Copy(s, 1, Pos(LineEnding, s) - 1);
end;

procedure TControlListRowsApartTest.FillTwins(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
var
  i: Integer;
begin
  FC[0].Visible := Odd(Index);
  for i := 0 to 1 do
  begin
    if FTwinSets = 'Left' then FC[i].Left := 30 + Index;
    if FTwinSets = 'Top' then FC[i].Top := 10 + Index;
    if FTwinSets = 'Width' then FC[i].Width := 30 + Index;
    if FTwinSets = 'Height' then FC[i].Height := 20 + Index;
  end;
end;

procedure TControlListRowsApartTest.NoteTwins(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);

  function Where(AControl: TControl): string;
  begin
    with AControl do Result := Format('%d,%d %dx%d', [Left, Top, Width, Height]);
  end;

begin
  if FC[0].Visible and (FBad = '') and (Where(FC[0]) <> Where(FC[1])) then
    FBad := Format('row %d: %s, and the one that always shows %s', [Index, Where(FC[0]),
      Where(FC[1])]);
end;

const
  CHorz: array[0..2] of TAnchors = ([akLeft], [akRight], [akLeft, akRight]);
  CVert: array[0..2] of TAnchors = ([akTop], [akBottom], [akTop, akBottom]);
  CHorzNames: array[0..2] of string = ('left', 'right', 'left and right');
  CVertNames: array[0..2] of string = ('top', 'bottom', 'top and bottom');

{ Red when a control that is hidden at rest keeps the place it had in an item of another size: a
  handler that sets one of its bounds leaves the others to where the item at rest has them. }
procedure TControlListRowsApartTest.TestAHiddenControlFollowsTheItem;
const
  CSets: array[0..4] of string = ('nothing', 'Left', 'Top', 'Width', 'Height');
var
  h, v, k, auto: Integer;
  what: string;

  procedure Check(const AStep: string);
  begin
    FList.Invalidate;
    PaintOnce(FList);
    AssertEquals(what + AStep, '', FBad);
  end;

begin
  for auto := 0 to 1 do
    for h := 0 to 2 do
      for v := 0 to 2 do
        for k := 0 to High(CSets) do
        begin
          if (auto = 1) and (k > 2) then Continue;   { it has its size from its caption }
          NewList;
          FList.ItemCount := 2;
          FList.OnBeforeDrawItem := @FillTwins;
          FList.OnAfterDrawItem := @NoteTwins;
          if auto = 1 then
          begin
            AddLabel(200, 10, 40, 20).AutoSize := True;
            AddLabel(200, 10, 40, 20).AutoSize := True;
          end
          else
          begin
            AddShape(200, 10, 40, 20);
            AddShape(200, 10, 40, 20);
          end;
          FC[0].Anchors := CHorz[h] + CVert[v];
          FC[1].Anchors := CHorz[h] + CVert[v];
          FC[0].Visible := False;
          FTwinSets := CSets[k];
          what := Format('%s, %s, auto-sized %d, %s is set, ', [CHorzNames[h], CVertNames[v], auto,
            CSets[k]]);
          Check('as made');
          FList.Width := 400;
          Check('wider');
          if (h = 1) and (k in [0, 2]) and (auto = 0) then
            AssertEquals(what + 'at the right edge', 300, FC[0].Left);
          FList.Width := 500;
          Check('wider still');
          FList.Width := 270;
          Check('narrower');
          FList.ItemHeight := 130;
          Check('higher');
          FList.ItemHeight := 80;
          Check('lower');
        end;
end;

{ Red when a control that is hidden while the form is scaled comes out in another place than one
  that shows, or drifts a little further with every change of the scale. }
procedure TControlListRowsApartTest.TestAHiddenControlIsScaledLikeOneThatShows;
var
  h, v, early, i: Integer;
  what: string;

  procedure Check(const AStep: string);
  begin
    FList.Invalidate;
    PaintOnce(FList);
    AssertEquals(what + AStep, '', FBad);
  end;

begin
  if FForm.Font.PixelsPerInch <> 96 then Ignore('needs a screen of 96 px per inch');
  for early := 0 to 1 do
    for h := 0 to 2 do
      for v := 0 to 2 do
      begin
        NewList;
        FList.ItemCount := 2;
        FList.OnBeforeDrawItem := @FillTwins;
        FList.OnAfterDrawItem := @NoteTwins;
        AddShape(200, 10, 40, 20).Name := 'Hidden';
        AddShape(200, 10, 40, 20).Name := 'Shown';
        FC[0].Anchors := CHorz[h] + CVert[v];
        FC[1].Anchors := CHorz[h] + CVert[v];
        FC[0].Visible := False;
        what := Format('%s, %s, painted before %d, ', [CHorzNames[h], CVertNames[v], 1 - early]);
        if early = 0 then Check('100%');
        for i := 1 to 2 do
        begin
          Rescale(96, 144);
          Check('150%');
          AssertEquals(what + 'as large as it should be', 60, FC[0].Width);
          Rescale(144, 96);
          Check('back at 100%');
          AssertEquals(what + 'where it was', 200, FC[0].Left);
          AssertEquals(what + 'where it was', 10, FC[0].Top);
        end;
        FList.Width := 400;
        Check('wider');
        FList.Width := 300;
        FList.OnBeforeDrawItem := nil;
        AssertEquals(what + 'written', Written('Shown', 'Left'), Written('Hidden', 'Left'));
        AssertEquals(what + 'written', Written('Shown', 'Width'), Written('Hidden', 'Width'));
        AssertEquals(what + 'written', Written('Shown', 'Top'), Written('Hidden', 'Top'));
        AssertEquals(what + 'written', Written('Shown', 'Height'), Written('Hidden', 'Height'));
      end;
end;

procedure TControlListRowsApartTest.FillInTurn(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
var
  i: Integer;
begin
  for i := 0 to FCount - 1 do FC[i].Visible := i <> Index;
end;

procedure TControlListRowsApartTest.ShowInParts(Sender: TObject; ACanvas: TCanvas;
  Index: Integer; ARect: TRect; AState: TOwnerDrawState);
var
  i: Integer;
begin
  for i := 0 to FCount - 1 do
    FC[i].Visible := (Index = FList.ItemCount - 1) or ((Index = 0) = (i = 1));
end;

procedure TControlListRowsApartTest.ShowAll(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
var
  i: Integer;
begin
  for i := 0 to FCount - 1 do FC[i].Visible := True;
end;

function TControlListRowsApartTest.OrderIn(AParent: TWinControl): string;
var
  p, i: Integer;
  c: TControl;
begin
  Result := '';
  for p := 0 to 400 do
    for i := 0 to AParent.ControlCount - 1 do
    begin
      c := AParent.Controls[i];
      if ((c.Align in [alLeft, alRight]) and (c.Left = p))
        or ((c.Align in [alTop, alBottom]) and (c.Top = p)) then
        Result := Result + IntToStr(c.Tag);
    end;
end;

procedure TControlListRowsApartTest.ReadTheOrder(Sender: TObject; ACanvas: TCanvas;
  Index: Integer; ARect: TRect; AState: TOwnerDrawState);
begin
  if Index = FList.ItemCount - 1 then FReads := OrderIn(FC[0].Parent);
end;

procedure TControlListRowsApartTest.NoteTheTurns(Sender: TObject; ACanvas: TCanvas;
  Index: Integer; ARect: TRect; AState: TOwnerDrawState);
var
  i, p, last: Integer;
  s: string;
  wrong: Boolean;
begin
  last := Low(Integer);
  wrong := False;
  s := '';
  for i := 0 to FCount - 1 do
    if FC[i].Visible then
    begin
      if FC[i].Align in [alLeft, alRight] then p := FC[i].Left else p := FC[i].Top;
      if p <= last then wrong := True;
      last := p;
      s := s + Format('%d at %d ', [i, p]);
    end;
  if wrong and (FBad = '') then FBad := Format('row %d: %s', [Index, s]);
end;

{ Red when the order of aligned controls is the one in which the rows happen to show them, and
  not the one they were put in: two are hidden at rest, and the first row shows the second. }
procedure TControlListRowsApartTest.TestAHiddenControlHasItsTurn;
var
  a, way, i: Integer;
  where: string;
begin
  for a := 0 to High(CSides) do
    for way := 0 to 3 do
    begin
      if (way = 2) and (FForm.Font.PixelsPerInch <> 96) then Continue;
      NewList;
      FList.OnBeforeDrawItem := @FillInTurn;
      FList.OnAfterDrawItem := @NoteTheTurns;
      if way = 1 then PaintOnce(FList);   { they are added to a list that is on screen }
      for i := 0 to 2 do
      begin
        AddShape(10 + 40 * i, 5 + 25 * i, 30, 20).Visible := i = 2;
        FC[i].Align := CSides[a];
      end;
      case way of
        2: Rescale(96, 144);
        3: FList.ItemHeight := 110;   { laid out once before the first painting }
      end;
      PaintOnce(FList);
      AssertEquals(Format('%s, way %d', [CSideNames[a], way]), '', FBad);
      FList.Width := 400;
      FList.Invalidate;
      PaintOnce(FList);
      AssertEquals(Format('%s, way %d, wider', [CSideNames[a], way]), '', FBad);
      if way = 2 then Rescale(144, 96);
      { In the form file each has a place of its own, as in the designer. }
      FList.OnBeforeDrawItem := nil;
      for i := 0 to 2 do FC[i].Name := 'Side' + IntToStr(i);
      if CSides[a] in [alLeft, alRight] then where := 'Left' else where := 'Top';
      for i := 1 to 2 do
        AssertTrue(Format('%s, way %d, number %d in the form file', [CSideNames[a], way, i]),
          StrToInt(Written('Side' + IntToStr(i - 1), where))
          < StrToInt(Written('Side' + IntToStr(i), where)));
    end;
end;

{ Red when a control that is added to a list on screen, and hidden, or beside hidden ones, gets
  another turn than one that shows beside others that show. The first and the last of four are on
  screen, the two between them are hidden; the new ones come before the first, between those that
  show, or behind the last. }
procedure TControlListRowsApartTest.TestAControlAddedLaterHasItsTurnHiddenOrNot;
const
  CAt: array[0..2] of Integer = (-20, 20, 40);
  COld = 4;
var
  a, where, hidden, i, k, first: Integer;
  c: TShape;
  order: array[0..COld + 1] of TControl;
begin
  for a := 0 to High(CSides) do
    for where := 0 to High(CAt) do
      for hidden := 0 to 3 do
      begin
        NewList;
        FList.ItemHeight := 200;
        FList.ItemCount := 2;
        FList.OnBeforeDrawItem := nil;
        FList.OnAfterDrawItem := nil;
        for i := 0 to COld - 1 do
        begin
          AddShape(10 + 40 * i, 5 + 40 * i, 30, 30).Visible := i in [0, COld - 1];
          FC[i].Align := CSides[a];
        end;
        PaintOnce(FList);
        { The two that show stand beside each other now, 30 apart. }
        for i := 0 to 1 do
        begin
          c := TShape.Create(FList);
          k := CAt[where] + 5 * i;
          if CSides[a] = alRight then Inc(k, FC[0].Left);
          if CSides[a] = alBottom then Inc(k, FC[0].Top);
          c.SetBounds(k, k, 30, 30);
          c.Align := CSides[a];
          c.Visible := (hidden shr i) and 1 = 0;
          FList.AddControlToItem(c);
          Take(c);
        end;
        FList.OnBeforeDrawItem := @ShowAll;
        FList.OnAfterDrawItem := @NoteTheTurns;
        { In the order they have to stand in, for NoteTheTurns. The hidden ones keep their places
          between their neighbours, on the far side of new ones there. }
        for i := 0 to COld + 1 do order[i] := FC[i];
        first := COld;
        case where of
          0: first := 0;
          1: if CSides[a] in [alRight, alBottom] then first := COld - 1 else first := 1;
        end;
        FC[first] := order[COld];
        FC[first + 1] := order[COld + 1];
        for i := first to COld - 1 do FC[i + 2] := order[i];
        FList.Invalidate;
        PaintOnce(FList);
        AssertEquals(Format('%s, new ones at %d, hidden: %d', [CSideNames[a], CAt[where], hidden]),
          '', FBad);
        FList.Width := 400;
        FList.Invalidate;
        PaintOnce(FList);
        AssertEquals(Format('%s, new ones at %d, hidden: %d, wider', [CSideNames[a], CAt[where],
          hidden]), '', FBad);
      end;
end;

{ Red when a control that is added after the item was laid out, but not painted yet, comes behind
  a hidden one that was put behind it. }
procedure TControlListRowsApartTest.TestAControlAddedBeforeTheFirstPainting;
var
  a, hidden: Integer;
  c: TControl;
begin
  for a := 0 to High(CSides) do
    for hidden := 0 to 1 do
    begin
      NewList;
      AddShape(60, 30, 30, 20).Align := CSides[a];
      AddShape(110, 55, 30, 20).Align := CSides[a];
      if CSides[a] in [alTop, alLeft] then c := FC[0] else c := FC[1];
      c.Visible := False;
      FList.ItemHeight := 110;
      { Before the two, or behind them where the first is the one at the end. }
      if CSides[a] in [alTop, alLeft] then
      begin
        AddShape(10, 5, 30, 20).Align := CSides[a];
        FC[2].Visible := hidden = 0;
        c := FC[2];
        FC[2] := FC[1];
        FC[1] := FC[0];
        FC[0] := c;
      end
      else
      begin
        AddShape(160, 80, 30, 20).Align := CSides[a];
        FC[2].Visible := hidden = 0;
      end;
      FList.OnBeforeDrawItem := @ShowAll;
      FList.OnAfterDrawItem := @NoteTheTurns;
      PaintOnce(FList);
      AssertEquals(Format('%s, hidden %d', [CSideNames[a], hidden]), '', FBad);
    end;
end;

procedure TControlListRowsApartTest.MakeAndFillInTurn(Sender: TObject; ACanvas: TCanvas;
  Index: Integer; ARect: TRect; AState: TOwnerDrawState);
var
  i: Integer;
begin
  if FCount = 0 then
    for i := 0 to 2 do AddShape(10 + 40 * i, 0, 30, 20).Align := alLeft;
  FillInTurn(Sender, ACanvas, Index, ARect, AState);
end;

{ Red when the handler makes the controls in the first row it is called for, and they come in the
  order in which the rows show them. }
procedure TControlListRowsApartTest.TestControlsMadeByTheFirstRow;
begin
  FList.OnBeforeDrawItem := @MakeAndFillInTurn;
  FList.OnAfterDrawItem := @NoteTheTurns;
  PaintOnce(FList);
  AssertEquals('setup: three were made', 3, FCount);
  AssertEquals('as they were put', '', FBad);
  FList.Invalidate;
  PaintOnce(FList);
  AssertEquals('painted again', '', FBad);
end;

{ Red when a handler that makes a hidden control as wide as it is high, or puts another one
  behind it, finds the place it had in an item of another size or none at all. }
procedure TControlListRowsApartTest.TestAHandlerReadsAHiddenControl;
begin
  AddShape(50, 0, 30, 20).Visible := False;
  FC[0].Align := alLeft;
  AddShape(0, 0, 40, 20).Align := alLeft;
  FMode := 'reads the first';
  FList.ItemCount := 3;
  PaintOnce(FList);
  AssertEquals('behind the one that shows', '40,100 40,100 40,100 ', FReads);
  FList.ItemHeight := 60;
  FReads := '';
  PaintOnce(FList);
  AssertEquals('in a lower item', '40,60 40,60 40,60 ', FReads);
end;

{ Red when a control that is taken out and put in again is taken for the one it was: its size, or
  whether it shows. The memory of a freed one is what the next one gets, and the list knew its
  controls by their address. }
procedure TControlListRowsApartTest.TestAControlPutInAgainIsANewOne;
var
  tall: Integer;
begin
  { Row 2 has three lines, and it is the last one. }
  AddLabel(10, 10, 60, 20);
  FMode := 'lines';
  FList.ItemCount := 3;
  PaintOnce(FList);
  tall := FC[0].Height;
  AssertTrue('setup: the lines need more than it was given', tall > 20);
  FMode := '';
  TTyLabel(FC[0]).Caption := 'x';
  FC[0].Parent := nil;
  FC[0].SetBounds(10, 10, 60, tall);
  FList.AddControlToItem(FC[0]);
  FSeen[0] := '';
  FList.Invalidate;
  PaintOnce(FList);
  AssertEquals('as high as it was made this time', Format('0: 10,10 60x%d  ', [tall]), FSeen[0]);
  { Hidden at rest, and the last row shows it. }
  NewList;
  FList.OnBeforeDrawItem := @ShowAll;
  AddShape(10, 0, 30, 20).Visible := False;
  FC[0].Align := alLeft;
  PaintOnce(FList);
  FC[0].Parent := nil;
  FC[0].SetBounds(10, 0, 50, 20);
  FList.AddControlToItem(FC[0]);
  AddShape(60, 0, 20, 20).Align := alLeft;
  FList.OnAfterDrawItem := @NoteTheTurns;
  PaintOnce(FList);
  AssertEquals('the first one is the first', '', FBad);
end;

{ Red when a control that code sends to the other side keeps the turn it had: it stands where it
  is put, as on a panel. }
procedure TControlListRowsApartTest.TestAControlSentToTheOtherSide;
var
  a, painted: Integer;
const
  COther: array[0..3] of TAlign = (alBottom, alTop, alRight, alLeft);
begin
  for a := 0 to High(CSides) do
    for painted := 0 to 1 do
    begin
      NewList;
      { It is the first of all, and the last from the other side. }
      case CSides[a] of
        alTop, alLeft:
        begin
          AddShape(0, 0, 30, 20).Align := CSides[a];
          AddShape(200, 50, 30, 20).Align := COther[a];
          AddShape(240, 75, 30, 20).Align := COther[a];
        end;
      else
        begin
          AddShape(240, 75, 30, 20).Align := CSides[a];
          AddShape(0, 0, 30, 20).Align := COther[a];
          AddShape(40, 25, 30, 20).Align := COther[a];
        end;
      end;
      if painted = 1 then
        PaintOnce(FList)
      else
        FList.ItemHeight := 90;
      FC[0].Align := COther[a];
      PaintOnce(FList);
      if CSides[a] = alLeft then
        AssertTrue(Format('painted before %d: %d, %d, %d', [painted, FC[0].Left, FC[1].Left,
          FC[2].Left]), (FC[0].Left < FC[1].Left) and (FC[1].Left < FC[2].Left))
      else if CSides[a] = alRight then
        AssertTrue(Format('painted before %d: %d, %d, %d', [painted, FC[1].Left, FC[2].Left,
          FC[0].Left]), (FC[1].Left < FC[2].Left) and (FC[2].Left < FC[0].Left))
      else if CSides[a] = alTop then
        AssertTrue(Format('painted before %d: %d, %d, %d', [painted, FC[0].Top, FC[1].Top,
          FC[2].Top]), (FC[0].Top < FC[1].Top) and (FC[1].Top < FC[2].Top))
      else
        AssertTrue(Format('painted before %d: %d, %d, %d', [painted, FC[1].Top, FC[2].Top,
          FC[0].Top]), (FC[1].Top < FC[2].Top) and (FC[2].Top < FC[0].Top));
    end;
end;

procedure TControlListRowsApartTest.EnableAndAsk(Sender: TObject; AIndex: Integer;
  var AEnabled: Boolean);
begin
  Inc(FDepth);
  FDeepest := Math.Max(FDeepest, FDepth);
  if (FAsks = 2) and (AIndex <> 5) then FList.IsItemEnabled(5);
  if FDepth < 20 then
    if FAsks = 1 then
      At(AIndex, 65)
    else
      FList.IsControlVisible(AIndex, FC[0]);
  Dec(FDepth);
end;

{ Red when an OnEnableItem that asks which controls its row shows is asked in its turn for that,
  without end: what a row shows may depend on whether it is enabled. }
procedure TControlListRowsApartTest.TestAnEnableHandlerMayAskAboutItsRow;
var
  i, q: Integer;
begin
  for q := 0 to 2 do   { 2: whether another row is enabled, and then as 0 }
  begin
    NewList;
    FAsks := q;
    AddShape(60, 0, 50, 20);
    FHide := 0;
    PaintOnce(FList);
    FDeepest := 0;
    FList.OnEnableItem := @EnableAndAsk;
    FList.Invalidate;
    AssertFalse('hidden in row 1', FList.IsControlVisible(1, FC[0]));
    AssertTrue('shown in row 2', At(2, 65) = FC[0]);
    AssertEquals(Format('question %d', [q]), 1 + q div 2, FDeepest);
    PaintOnce(FList);
    AssertEquals(Format('question %d while painting', [q]), 1 + q div 2, FDeepest);
    for i := 0 to 5 do
      AssertEquals(Format('row %d', [i]), not Odd(i), FList.IsControlVisible(i, FC[0]));
  end;
end;

{ Red when a label that has grown for its text and is moved by code just before the item changes
  its size stays behind: the place was then taken for one in the item of the new size. }
procedure TControlListRowsApartTest.TestMovedJustBeforeTheItemIsResized;
var
  was: Integer;

  procedure Make;
  begin
    NewList;
    AddLabel(200, 10, 60, 20).Name := 'Grown';
    AddShape(200, 70, 60, 20).Name := 'Other';
    FC[0].Anchors := [akTop, akRight];
    FC[1].Anchors := [akTop, akRight];
    FMode := 'lines';
    FList.ItemCount := 3;
    PaintOnce(FList);
    AssertTrue('setup: it has grown', FC[0].Height > 20);
    was := FC[0].Parent.Width;
    FC[0].Left := 100;
    FC[1].Left := 100;
  end;

begin
  Make;
  FList.Width := 400;
  PaintOnce(FList);
  AssertEquals('the other one', 200, FC[1].Left);
  AssertEquals('the label', 200, FC[0].Left);
  { In a form file it has the place it has in the designer's item, which is as wide as the list. }
  Make;
  AssertEquals('the other one, written', IntToStr(100 + 300 - was), Written('Other', 'Left'));
  AssertEquals('the label, written', IntToStr(100 + 300 - was), Written('Grown', 'Left'));
  AssertEquals('as high as it was made', '20', Written('Grown', 'Height'));
end;

{ Red when the width or the height that the layout gives an auto-sized label is taken for its own:
  a row that sets another of its bounds would start from what the row before made of it, and from
  nothing after an item that was too small for it. }
procedure TControlListRowsApartTest.TestAnAutoSizedControlHeldAtBothSides;
var
  k: Integer;

  { Whatever row was painted last when the item is laid out again: row 1 has another FC[0]. The
    handler finds the same item in every row, too. }
  procedure RelaidAfterRow1(const AWhat: string);
  var
    i: Integer;
    found: string;
  begin
    FList.UpdateItem(1);
    PaintOnce(FList);
    if FC[1].Anchors = [akLeft, akTop, akRight] then
      FList.ItemHeight := 110
    else
      FList.Width := 280;
    FReads := '';
    PaintOnce(FList);
    AssertEquals(AWhat + ', laid out after row 1', '', FBad);
    found := Copy(FReads, 1, Pos(';', FReads));
    AssertTrue('setup: it was read', found <> '');
    for i := 1 to 5 do found := found + Copy(FReads, 1, Pos(';', FReads));
    AssertEquals(AWhat + ', as large in each row before it is filled', found, FReads);
  end;

begin
  for k := 0 to 1 do
  begin
    NewList;
    AddLabel(20, 10, 60, 20).WordWrap := k = 1;
    TTyLabel(FC[0]).AutoSize := True;
    FC[0].Anchors := [akLeft, akTop, akRight];
    AddShape(0, 40, 10, 10);
    FMode := 'place';
    PaintInManyOrders;
    AssertEquals(Format('in any order, %d', [k]), '', FBad);
    AssertTrue('setup: row 1 is another one', FSeen[1] <> FSeen[2]);
    AssertEquals('as wide as it was made', 60, FC[0].Width);
    { 100 less than the item it was made in, and 60 are its own. }
    FList.Width := 200;
    FList.OnAfterDrawItem := nil;
    PaintOnce(FList);
    FList.OnAfterDrawItem := @Note;
    FList.Width := 300;
    PaintOnce(FList);
    AssertEquals(Format('after a narrow item, %d', [k]), '', FBad);
  end;
  { The same for its height. }
  NewList;
  AddLabel(20, 10, 60, 40).AutoSize := True;
  FC[0].Anchors := [akLeft, akTop, akBottom];
  FMode := 'place down';
  PaintInManyOrders;
  AssertEquals('in any order, held above and below', '', FBad);
  AssertEquals('as high as it was made', 40, FC[0].Height);
  FList.ItemHeight := 40;
  FList.OnAfterDrawItem := nil;
  PaintOnce(FList);
  FList.OnAfterDrawItem := @Note;
  FList.ItemHeight := 100;
  PaintOnce(FList);
  AssertEquals('after a low item', '', FBad);
  { It begins where another one ends, which is somewhere else in row 1. }
  NewList;
  AddShape(0, 0, 200, 20);
  AddLabel(200, 0, 80, 20).AutoSize := True;
  FC[1].AnchorSideLeft.Control := FC[0];
  FC[1].AnchorSideLeft.Side := asrBottom;
  FC[1].Anchors := [akLeft, akTop, akRight];
  FMode := 'beside, and its top';
  PaintInManyOrders;
  AssertEquals('beside another one', '', FBad);
  AssertTrue('up to 280 in row 1: ' + FSeen[1], Pos('1: 20,11 260x', FSeen[1]) > 0);
  AssertTrue('and in row 2: ' + FSeen[2], Pos('1: 200,12 80x', FSeen[2]) > 0);
  RelaidAfterRow1('beside another one');
  NewList;
  AddShape(0, 0, 20, 60);
  AddLabel(0, 60, 80, 30).AutoSize := True;
  FC[1].AnchorSideTop.Control := FC[0];
  FC[1].AnchorSideTop.Side := asrBottom;
  FC[1].Anchors := [akLeft, akTop, akBottom];
  FMode := 'below, and its left';
  PaintInManyOrders;
  AssertEquals('below another one', '', FBad);
  AssertTrue('down to 90 in row 1: ' + FSeen[1], Pos('1: 11,20 ', FSeen[1]) > 0);
  AssertTrue('and in row 2: ' + FSeen[2], Pos('1: 12,60 ', FSeen[2]) > 0);
  RelaidAfterRow1('below another one');
  { A size that code gives it counts from where it is, not from where it was made. }
  NewList;
  AddShape(0, 0, 20, 20);
  AddShape(200, 40, 80, 20);
  FC[1].AnchorSideLeft.Control := FC[0];
  FC[1].AnchorSideLeft.Side := asrBottom;
  FC[1].Anchors := [akLeft, akTop, akRight];
  AddShape(100, 60, 10, 20);
  FC[2].AnchorSideTop.Control := FC[0];
  FC[2].AnchorSideTop.Side := asrBottom;
  FC[2].Anchors := [akLeft, akTop, akBottom];
  PaintOnce(FList);
  AssertEquals('setup: they begin at the first one', '0: 0,0 20x20  1: 20,40 260x20  2: 100,20 10x60  ',
    FSeen[1]);
  FC[1].Width := 100;
  FC[2].Height := 30;
  FList.Width := 340;
  FList.ItemHeight := 110;
  FSeen[1] := '';
  PaintOnce(FList);
  AssertEquals('as much larger as the item', '0: 0,0 20x20  1: 20,40 140x20  2: 100,20 10x40  ',
    FSeen[1]);
end;

procedure TControlListRowsApartTest.SpaceAfter(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
begin
  FSeen[Index] := IntToStr(FC[0].Left);
  FC[0].BorderSpacing.Left := 25;
end;

procedure TControlListRowsApartTest.FreeTheNext(Sender: TObject);
begin
  FC[1].OnChangeBounds := nil;
  FreeAndNil(FC[2]);
end;

procedure TControlListRowsApartTest.FreeAsTheyGoBack(Sender: TObject; ACanvas: TCanvas;
  Index: Integer; ARect: TRect; AState: TOwnerDrawState);
begin
  if (Index = 1) and (FC[2] <> nil) then FC[1].OnChangeBounds := @FreeTheNext;
end;

{ Red when the list goes on with a control that the OnChangeBounds of another one has freed
  while the controls of a row go back: an access violation. }
procedure TControlListRowsApartTest.TestAControlMayGoWhileTheOthersGoBack;
begin
  FHide := 0;
  AddShape(0, 0, 30, 20).Align := alLeft;
  AddShape(30, 0, 40, 20).Align := alLeft;
  AddShape(100, 0, 40, 20);
  AddShape(200, 0, 40, 20).Anchors := [akTop, akRight];
  FList.OnAfterDrawItem := @FreeAsTheyGoBack;
  PaintOnce(FList);
  AssertTrue('precondition: it is gone', FC[2] = nil);
  AssertEquals('three are left', 3, FList.ItemControls.ControlCount);
  FList.Width := 350;
  PaintOnce(FList);
  AssertEquals('the last one follows the item', 250, FC[3].Left);
end;

procedure TControlListRowsApartTest.RaiseOnce(Sender: TObject);
begin
  FC[1].OnChangeBounds := nil;
  raise EAbort.Create('an OnChangeBounds that fails');
end;

{ Red when an OnChangeBounds that raises during a layout leaves a control shown that is hidden:
  the layout shows every one for a moment, and the second moves for the first. }
procedure TControlListRowsApartTest.TestAHiddenControlStaysHiddenWhenALayoutFails;
var
  raised: Boolean;
begin
  AddShape(0, 0, 30, 20).Align := alLeft;
  AddShape(30, 0, 40, 20).Align := alLeft;
  FC[0].Visible := False;
  PaintOnce(FList);
  AssertEquals('precondition: the second has its place', 0, FC[1].Left);
  FC[1].OnChangeBounds := @RaiseOnce;
  raised := False;
  try
    FList.Width := 350;
    PaintOnce(FList);
  except
    on EAbort do raised := True;
  end;
  AssertTrue('precondition: it raised', raised);
  AssertFalse('hidden still', FC[0].Visible);
  FList.Invalidate;
  PaintOnce(FList);
  AssertFalse('and after the next painting', FC[0].Visible);
  AssertEquals('and the second is where it was', 0, FC[1].Left);
end;

{ Red when a property the layout depends on is set after a row, and no row shows it. }
procedure TControlListRowsApartTest.TestALayoutPropertySetAfterARow;
var
  i: Integer;
begin
  AddShape(0, 0, 30, 20).Align := alLeft;
  FList.OnAfterDrawItem := @SpaceAfter;
  PaintOnce(FList);
  AssertEquals('row 0 was painted before that', '0', FSeen[0]);
  for i := 1 to 5 do
    AssertEquals(Format('row %d', [i]), '25', FSeen[i]);
  FList.Invalidate;
  PaintOnce(FList);
  AssertEquals('row 0, painted again', '25', FSeen[0]);
end;

const
  CTableLeft = 20;
  CTableTop = 10;
  CTableWidth = 40;
  CTableHeight = 20;

procedure TControlListRowsApartTest.FillByTheArithmetic(Sender: TObject; ACanvas: TCanvas;
  Index: Integer; ARect: TRect; AState: TOwnerDrawState);
begin
  if FShownByOdd then FC[0].Visible := Odd(Index);
  if FGrows and (Index = FList.ItemCount - 1) then
    TTyLabel(FC[0]).Caption := 'a'#10'b'#10'c'
  else
    TTyLabel(FC[0]).Caption := 'x';
  if FTwinSets = 'Left' then FC[0].Left := 10 + Index;
  if FTwinSets = 'Top' then FC[0].Top := 10 + Index;
end;

{ What an anchor means, without asking the LCL: the distance to each side the control is held at
  stays, and where it is held at one side only its size does. A label is never lower than its
  lines, and grows away from the side it is held at. }
procedure TControlListRowsApartTest.NoteTheArithmetic(Sender: TObject; ACanvas: TCanvas;
  Index: Integer; ARect: TRect; AState: TOwnerDrawState);
var
  c: TControl;
  r: TRect;
  w, h, least: Integer;

  function Px(AValue: Integer): Integer;
  begin
    Result := AValue * FScale div 96;
  end;

begin
  c := FC[0];
  if not c.Visible or (FBad <> '') then Exit;
  w := FList.ItemRect(Index).Right - FList.ItemRect(Index).Left;
  h := FList.ItemRect(Index).Bottom - FList.ItemRect(Index).Top;
  least := c.Constraints.EffectiveMinHeight;
  if akLeft in FAnchors then r.Left := Px(CTableLeft)
  else r.Left := w - Px(FFromRight) - Px(CTableWidth);
  if akRight in FAnchors then r.Right := w - Px(FFromRight)
  else r.Right := r.Left + Px(CTableWidth);
  if akTop in FAnchors then
  begin
    r.Top := Px(CTableTop);
    if akBottom in FAnchors then r.Bottom := h - Px(FFromBottom)
    else r.Bottom := r.Top + Px(CTableHeight);
    r.Bottom := Math.Max(r.Bottom, r.Top + least);
  end
  else
  begin
    r.Bottom := h - Px(FFromBottom);
    r.Top := r.Bottom - Math.Max(Px(CTableHeight), least);
  end;
  { What the handler sets is its own. }
  if FTwinSets = 'Left' then begin r.Left := c.Left; r.Right := c.BoundsRect.Right; end;
  if FTwinSets = 'Top' then begin r.Top := c.Top; r.Bottom := c.BoundsRect.Bottom; end;
  if not EqualRect(r, c.BoundsRect) then
    FBad := Format('row %d: %d,%d %dx%d, by the arithmetic %d,%d %dx%d in %dx%d', [Index, c.Left,
      c.Top, c.Width, c.Height, r.Left, r.Top, r.Right - r.Left, r.Bottom - r.Top, w, h]);
end;

{ Every set of anchors, shown and hidden at rest, with a tall last row that shows it, or hides it,
  and without, in an item of every kind of other size. }
procedure TControlListRowsApartTest.TestEveryAnchorSetByTheArithmetic;
const
  CSets: array[0..2] of string = ('nothing', 'Left', 'Top');
  CRows: array[0..2] of Integer = (2, 4, 5);
var
  h, v, hidden, grown, k, early: Integer;
  what: string;

  procedure Check(const AStep: string);
  begin
    FList.Invalidate;
    PaintOnce(FList);
    AssertEquals(what + AStep, '', FBad);
  end;

begin
  if FForm.Font.PixelsPerInch <> 96 then Ignore('needs a screen of 96 px per inch');
  for h := 0 to 2 do
    for v := 0 to 2 do
      for hidden := 0 to 1 do
        for grown := 0 to High(CRows) do
          for k := 0 to High(CSets) do
            for early := 0 to 1 do
            begin
              if (early = 1) and (k > 0) then Continue;
              NewList;
              FList.Width := 160;
              FList.ItemHeight := 60;
              { Two rows: as it is made. Four: the last one is tall. Five: that one hides it. }
              FList.ItemCount := CRows[grown];
              FList.OnBeforeDrawItem := @FillByTheArithmetic;
              FList.OnAfterDrawItem := @NoteTheArithmetic;
              FAnchors := CHorz[h] + CVert[v];
              FTwinSets := CSets[k];
              FScale := 96;
              FShownByOdd := (hidden = 1) or (grown = 2);
              FGrows := grown > 0;
              AddLabel(CTableLeft, CTableTop, CTableWidth, CTableHeight).Anchors := FAnchors;
              FC[0].Visible := hidden = 0;
              FFromRight := FC[0].Parent.Width - CTableLeft - CTableWidth;
              FFromBottom := 60 - CTableTop - CTableHeight;
              what := Format('%s, %s, hidden at rest %d, a tall row %d, %s is set, scaled first %d, ',
                [CHorzNames[h], CVertNames[v], hidden, grown, CSets[k], early]);
              if early = 0 then Check('as made');
              FScale := 144;
              Rescale(96, 144);
              Check('150%');
              FList.Width := 330;
              Check('wider at 150%');
              FScale := 96;
              Rescale(144, 96);
              Check('back at 100%');
              FList.ItemHeight := 74;
              Check('higher');
              FList.Width := 150;
              Check('narrower');
              FScale := 144;
              Rescale(96, 144);
              Check('150% again');
              FScale := 96;
              Rescale(144, 96);
              FList.ItemHeight := 50;
              Check('back again and lower');
            end;
end;

procedure TControlListRowsApartTest.FreeWhenHot(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
begin
  if FC[1] = nil then Exit;
  FC[0].Visible := not Odd(Index);
  if odHotLight in AState then FreeAndNil(FC[1]);
end;

{ Red when a move of the pointer goes to a button that the row it is over has just freed: the row
  is painted to know where the button is. }
procedure TControlListRowsApartTest.TestAHandlerMayFreeTheButtonUnderThePointer;
var
  b: TTyControlListButton;
  r: TRect;
begin
  AddShape(0, 0, 90, 20);
  b := TTyControlListButton.Create(FList);
  b.SetBounds(100, 0, 50, 20);
  b.OnMouseMove := @NoteMove;
  FList.AddControlToItem(b);
  Take(b);
  FList.OnBeforeDrawItem := @FreeWhenHot;
  FList.OnAfterDrawItem := nil;
  PaintOnce(FList);
  FMoveX := -1;
  r := FList.ItemRect(1);
  FList.MoveTo(r.Left + 105, r.Top + 5);
  AssertTrue('the row freed it', FC[1] = nil);
  AssertEquals('it was told nothing', -1, FMoveX);
end;

procedure TControlListRowsApartTest.WriteOnTheWay(Sender: TObject; AIndex: Integer;
  AControl: TControl; var AVisible: Boolean);
begin
  if (AIndex = 1) and (FWritten = '') then FWritten := WrittenText;
end;

{ Red when a program that writes the form while a row is painted, from an event of the row, gets
  the rest of that row, or the item that the next rows find, laid out in another way. }
procedure TControlListRowsApartTest.TestWritingWhileARowIsPainted;
var
  found: string;
begin
  AddShape(0, 0, 60, 20).Align := alLeft;
  AddShape(60, 0, 50, 20).Align := alLeft;
  AddShape(110, 0, 50, 20).Align := alClient;
  FHide := 0;
  FMode := 'reads';
  PaintOnce(FList);
  AssertEquals('setup: row 1 is another one', '0: hidden  1: 0,0 50x100  2: 50,0 236x100  ',
    FSeen[1]);
  found := FReads;
  FReads := '';
  FList.OnShowControl := @WriteOnTheWay;
  FList.Invalidate;
  PaintOnce(FList);
  AssertEquals('what the rows find', found, FReads);
  AssertTrue('setup: it was written', FWritten <> '');
  AssertEquals('the row that was painted', '', FBad);
  FReads := '';
  FList.Invalidate;
  PaintOnce(FList);
  AssertEquals('and all of them after that', '', FBad);
  AssertEquals('and what they find', found, FReads);
end;

{ TControlListHandlersTest }

procedure TControlListHandlersTest.SetUp;
begin
  FForm := THostForm.CreateNew(nil);
  FList := TRowList.Create(FForm);
  FList.Parent := FForm;
  FList.SetBounds(0, 0, 300, 250);
  FList.ItemHeight := 40;
  FList.ItemCount := 6;
  FLabel := TTyLabel.Create(FForm);
  FLabel.AutoSize := False;
  FLabel.SetBounds(0, 0, 100, 30);
  FList.AddControlToItem(FLabel);
  FOther := TShape.Create(FForm);
  FOther.SetBounds(120, 0, 30, 30);
  FList.AddControlToItem(FOther);
  FList.OnBeforeDrawItem := @Before;
  FList.OnAfterDrawItem := @After;
  FRaiseIn := '';
  FHideOdd := False;
  FFilled := 0;
  FAsk := '';
  FInside := '';
  FResizes := '';
  ForgetTheDepth;
end;

procedure TControlListHandlersTest.TearDown;
begin
  FreeAndNil(FForm);
end;

procedure TControlListHandlersTest.ForgetTheDepth;
begin
  FDepth := 0;
  FDeepest := 0;
end;

procedure TControlListHandlersTest.MayRaise(const AEvent: string; AIndex: Integer);
begin
  if (AIndex <> 2) or (FRaiseIn <> AEvent) then Exit;
  FRaiseIn := '';
  raise EAbort.Create('once');
end;

procedure TControlListHandlersTest.Before(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
begin
  if Index = 2 then Inc(FFilled);
  if FHideOdd then FOther.Visible := not Odd(Index);
  MayRaise('before', Index);
end;

procedure TControlListHandlersTest.After(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
begin
  MayRaise('after', Index);
end;

procedure TControlListHandlersTest.ShowMayRaise(Sender: TObject; AIndex: Integer;
  AControl: TControl; var AVisible: Boolean);
begin
  if AControl = FOther then MayRaise('show', AIndex);
end;

procedure TControlListHandlersTest.TurnOffAndRepaint(Sender: TObject; AIndex: Integer;
  AControl: TControl; var AVisible: Boolean);
begin
  while (AIndex = 2) and (FRepaints > 0) do
  begin
    Dec(FRepaints);
    FList.RowCache := False;
    PaintOnce(FList);
  end;
end;

function TControlListHandlersTest.PaintRaises: Boolean;
begin
  Result := False;
  try
    PaintOnce(FList);
  except
    on EAbort do Result := True;
  end;
end;

{ #728. A picture is a TBitmap with its canvas and its pixels: counted here by the memory that
  stays, and on Windows by the GDI objects as well. }
procedure TControlListHandlersTest.TestWithoutARowCacheNoPictureIsKept;
begin
  PaintOnce(FList);
  AssertEquals('setup: all six', 6, FList.KeptRowCount);
  FList.RowCache := False;
  FFilled := 0;
  PaintOnce(FList);
  AssertTrue('painted afresh', FFilled > 0);
  AssertEquals('the pictures are gone', 0, FList.KeptRowCount);
  FList.RowCache := True;
  PaintOnce(FList);
  AssertEquals('kept again', 6, FList.KeptRowCount);
  FFilled := 0;
  PaintOnce(FList);
  AssertEquals('and used', 0, FFilled);
end;

{ The handler of a row turns the pictures off and lets the list repaint, twice, before it returns:
  the picture it is asked for is still being filled. }
procedure TControlListHandlersTest.TestTheRowCacheTurnedOffInARepaintFromAHandler;
begin
  FList.OnShowControl := @TurnOffAndRepaint;
  FRepaints := 2;
  PaintOnce(FList);
  AssertEquals('setup: it did', 0, FRepaints);
  FList.OnShowControl := nil;
  PaintOnce(FList);
  AssertEquals('gone with the next painting', 0, FList.KeptRowCount);
end;

procedure TControlListHandlersTest.TestAFreedListLeavesNoPictures;
const
  CLists = 20;
  CRows = 6;

  procedure OneList;
  var
    l: TTyControlList;
  begin
    l := TTyControlList.Create(nil);
    try
      l.Parent := FForm;
      l.SetBounds(0, 0, 200, 260);
      l.ItemHeight := 40;
      l.ItemCount := CRows;
      PaintOnce(l);
      AssertEquals('setup: it keeps its rows', CRows, l.KeptRowCount);
    finally
      l.Free;
    end;
  end;

var
  i: Integer;
  used: Int64;
  {$IFDEF LCLWin32}
  gdi: Integer;
  {$ENDIF}
begin
  for i := 1 to 3 do OneList;   { what the theme and the painter keep }
  used := GetFPCHeapStatus.CurrHeapUsed;
  {$IFDEF LCLWin32}
  gdi := GetGuiResources(GetCurrentProcess, GR_GDIOBJECTS);
  {$ENDIF}
  for i := 1 to CLists do OneList;
  used := Int64(GetFPCHeapStatus.CurrHeapUsed) - used;
  AssertTrue(Format('%d lists of %d rows leave %d bytes', [CLists, CRows, used]),
    used < CLists * CRows * 100);
  {$IFDEF LCLWin32}
  gdi := Integer(GetGuiResources(GetCurrentProcess, GR_GDIOBJECTS)) - gdi;
  AssertTrue(Format('%d lists of %d rows leave %d GDI objects', [CLists, CRows, gdi]),
    gdi < CLists);
  {$ENDIF}
end;

{ #732: whatever handler it was, and whether or not the rows are laid out alike. }
procedure TControlListHandlersTest.TestARowThatRaisedIsDrawnAgain;
const
  CEvents: array[0..2] of string = ('before', 'show', 'after');
var
  e: string;
  differ: Boolean;
  was: Integer;
begin
  FList.OnShowControl := @ShowMayRaise;
  for differ := False to True do
    for e in CEvents do
    begin
      FHideOdd := differ;
      FList.Invalidate;
      FRaiseIn := e;
      AssertTrue(e + ': it raised', PaintRaises);
      was := FFilled;
      AssertFalse(e + ': it raises once', PaintRaises);
      AssertEquals(e + ': the row is drawn again', was + 1, FFilled);
      AssertFalse(PaintRaises);
      AssertEquals(e + ': and kept now', was + 1, FFilled);
    end;
end;

{ #732, the other road: a row that is painted because something asked where its controls are. }
procedure TControlListHandlersTest.TestARowThatRaisedForAnAnswerIsDrawnAgain;
var
  cached, raised: Boolean;
  was: Integer;
begin
  FHideOdd := True;
  for cached := True downto False do
  begin
    FList.RowCache := cached;
    FList.Invalidate;
    AssertFalse('the rows differ', PaintRaises);
    FList.UpdateItem(2);
    FRaiseIn := 'after';
    raised := False;
    try
      FList.IsControlVisible(2, FOther);
    except
      on EAbort do raised := True;
    end;
    AssertTrue('the answer raised', raised);
    was := FFilled;
    AssertTrue('shown in row 2', FList.IsControlVisible(2, FOther));
    AssertEquals('it was painted again for the answer', was + 1, FFilled);
    AssertTrue('and again', FList.IsControlVisible(2, FOther));
    AssertEquals('but once', was + 1, FFilled);
  end;
end;

{ What FAsk says, about the pair the handler is asked about; the depth is what an endless chain
  would run up. }
procedure TControlListHandlersTest.Ask(AIndex: Integer; AControl: TControl);
begin
  Inc(FDepth);
  FDeepest := Math.Max(FDeepest, FDepth);
  try
    if FDepth >= 40 then Exit;
    case FAsk of
      'shown': FInside := FInside +
        BoolToStr(FList.IsControlVisible(AIndex, AControl), 'y', 'n');
      'enabled': FInside := FInside +
        BoolToStr(FList.IsControlEnabled(AIndex, AControl), 'y', 'n');
      'item': FInside := FInside + BoolToStr(FList.IsItemEnabled(AIndex), 'y', 'n');
      'the other': if AControl = FLabel then
        FInside := FInside + BoolToStr(FList.IsControlVisible(AIndex, FOther), 'y', 'n');
      'the row''s picture is gone': if (FDepth = 1) and (AControl = FOther) then
        begin
          FList.UpdateItem(AIndex);
          FList.IsControlVisible(AIndex, FLabel);
          FInside := BoolToStr(FList.IsControlVisible(AIndex, FOther), 'y', 'n');
        end;
      'it lets the list repaint': if FDepth = 1 then
        begin
          FList.Invalidate;
          PaintOnce(FList);
          FInside := BoolToStr(FList.IsControlVisible(AIndex, AControl), 'y', 'n');
        end;
      'next shown': FList.IsControlVisible(AIndex + 1, AControl);
      'last shown': FList.IsControlVisible(AIndex - 1, AControl);
      'next item': FList.IsItemEnabled(AIndex + 1);
      'there and back': FList.IsControlVisible(5 - AIndex, AControl);
      'all':
        begin
          FList.IsControlVisible(AIndex, FLabel);
          FList.IsControlVisible(AIndex, FOther);
          FList.IsControlEnabled(AIndex, FLabel);
          FList.IsItemEnabled(AIndex);
        end;
    end;
  finally
    Dec(FDepth);
  end;
end;

procedure TControlListHandlersTest.ShowAndAsk(Sender: TObject; AIndex: Integer;
  AControl: TControl; var AVisible: Boolean);
begin
  Ask(AIndex, AControl);
  if AControl = FOther then AVisible := False;
end;

procedure TControlListHandlersTest.EnableAndAsk(Sender: TObject; AIndex: Integer;
  AControl: TControl; var AEnabled: Boolean);
begin
  Ask(AIndex, AControl);
  AEnabled := False;
end;

procedure TControlListHandlersTest.EnableItemAndAsk(Sender: TObject; AIndex: Integer;
  var AEnabled: Boolean);
begin
  Ask(AIndex, FLabel);
  AEnabled := False;
end;

{ #733. Inside the event the answer is the one without it; outside it is the handler's. }
procedure TControlListHandlersTest.TestTheUsualAnswerInsideOnShowControl;
begin
  FAsk := 'shown';
  FList.OnShowControl := @ShowAndAsk;
  AssertFalse('the handler hides it', FList.IsControlVisible(1, FOther));
  AssertEquals('the event came once', 1, FDeepest);
  AssertEquals('inside: its Visible', 'y', FInside);
  FInside := '';
  FOther.Visible := False;
  FList.IsControlVisible(1, FOther);
  AssertEquals('its Visible again', 'n', FInside);
  FOther.Visible := True;
  { in a list whose rows differ it is the one of that row }
  FHideOdd := True;
  FList.Invalidate;
  PaintOnce(FList);
  FInside := '';
  FList.IsControlVisible(1, FOther);
  FList.IsControlVisible(2, FOther);
  AssertEquals('hidden in row 1, shown in row 2', 'ny', FInside);
  AssertEquals('painting asks no deeper', 1, FDeepest);
  { and the next question raises the event as ever }
  FInside := '';
  FList.IsControlVisible(1, FOther);
  AssertEquals('asked again', 'n', FInside);
end;

procedure TControlListHandlersTest.TestTheUsualAnswerInsideOnEnableControl;
begin
  FAsk := 'enabled';
  FList.OnEnableControl := @EnableAndAsk;
  AssertFalse('the handler turns it off', FList.IsControlEnabled(1, FOther));
  AssertEquals('the event came once', 1, FDeepest);
  AssertEquals('inside: its Enabled', 'y', FInside);
  FInside := '';
  FOther.Enabled := False;
  FList.IsControlEnabled(1, FOther);
  AssertEquals('its Enabled again', 'n', FInside);
  FOther.Enabled := True;
  PaintOnce(FList);
  AssertEquals('while painting', 1, FDeepest);
end;

procedure TControlListHandlersTest.TestTheUsualAnswerInsideOnEnableItem;
begin
  FAsk := 'item';
  FList.OnEnableItem := @EnableItemAndAsk;
  AssertFalse('the handler turns it off', FList.IsItemEnabled(1));
  AssertEquals('the event came once', 1, FDeepest);
  AssertEquals('inside: enabled', 'y', FInside);
  PaintOnce(FList);
  AssertEquals('while painting', 1, FDeepest);
end;

{ Only the pair that is being asked about is answered without its event. }
procedure TControlListHandlersTest.TestAnotherQuestionInsideAHandlerRaisesItsEvent;
begin
  FAsk := 'the other';
  FList.OnShowControl := @ShowAndAsk;
  FList.IsControlVisible(1, FLabel);
  AssertEquals('the handler hides the other one', 'n', FInside);
  AssertEquals('its event came', 2, FDeepest);
  ForgetTheDepth;
  FAsk := 'there and back';
  FList.IsControlVisible(1, FLabel);
  AssertEquals('item 4 and back to item 1', 2, FDeepest);
  { nor is it the same question whether the control is enabled }
  FInside := '';
  FAsk := 'enabled';
  FList.OnEnableControl := @EnableAndAsk;
  FList.IsControlVisible(1, FOther);
  AssertEquals('inside its own event, and what that says', 'yn', FInside);
end;

procedure TControlListHandlersTest.TestNoChainOfQuestionsIsEndless;
const
  CAsks: array[0..4] of string = ('next shown', 'last shown', 'next item', 'there and back',
    'all');
var
  a: string;
begin
  FList.OnShowControl := @ShowAndAsk;
  FList.OnEnableControl := @EnableAndAsk;
  FList.OnEnableItem := @EnableItemAndAsk;
  for a in CAsks do
  begin
    ForgetTheDepth;
    FAsk := a;
    FList.IsControlVisible(3, FLabel);
    FList.IsControlEnabled(3, FLabel);
    FList.IsItemEnabled(3);
    AssertTrue(a + ': ' + IntToStr(FDeepest), FDeepest <= 8);
    FList.Invalidate;
    PaintOnce(FList);
    AssertTrue(a + ' while painting: ' + IntToStr(FDeepest), FDeepest <= 8);
  end;
end;

{ How much red there is in item 2, as the list paints it now. }
function TControlListHandlersTest.RedInItem2: Integer;
var
  b: TBitmap;
  r: TRect;
  x, y: Integer;
begin
  Result := 0;
  b := TBitmap.Create;
  try
    b.PixelFormat := pf24bit;
    b.SetSize(FList.Width, FList.Height);
    FList.RenderTo(b.Canvas);
    r := FList.ItemRect(2);
    for y := r.Top to r.Bottom - 1 do
      for x := r.Left to r.Right - 1 do
        if RedAt(b, x, y) then Inc(Result);
  finally
    b.Free;
  end;
end;

{ A handler's question may be what makes the list paint the very row it is asked about. The
  picture is the row's, with what the handler says about it, and is kept as such. }
procedure TControlListHandlersTest.TestAQuestionInsideAHandlerPaintsTheRowRight;
var
  was: Integer;
begin
  FHideOdd := True;
  FOther.Brush.Color := clRed;
  FOther.Pen.Color := clRed;
  AssertTrue('setup: it is red', RedInItem2 > 100);
  FList.OnShowControl := @ShowAndAsk;
  FList.Invalidate;
  PaintOnce(FList);
  FAsk := 'the row''s picture is gone';
  was := FFilled;
  AssertFalse('the handler hides it', FList.IsControlVisible(2, FOther));
  AssertEquals('setup: the row was painted for the question', was + 1, FFilled);
  AssertEquals('and the usual answer after that', 'y', FInside);
  FAsk := '';
  AssertEquals('hidden in the picture as well', 0, RedInItem2);
  AssertEquals('setup: which is that one', was + 1, FFilled);
end;

{ The same when the handler lets the window repaint while it answers a question of the program: a
  slow look-up that processes messages, say. }
procedure TControlListHandlersTest.TestARepaintInsideAHandlerDrawsTheRowsRight;
begin
  FOther.Brush.Color := clRed;
  FOther.Pen.Color := clRed;
  AssertTrue('setup: it is red', RedInItem2 > 100);
  FList.OnShowControl := @ShowAndAsk;
  FAsk := 'it lets the list repaint';
  AssertFalse('the handler hides it', FList.IsControlVisible(2, FOther));
  AssertTrue('setup: the event came in that painting', FDeepest = 2);
  AssertEquals('and the usual answer after that', 'y', FInside);
  FAsk := '';
  AssertEquals('and in the picture', 0, RedInItem2);
end;

procedure TControlListHandlersTest.NoteSize(Sender: TObject);
begin
  with FList.ItemRect(0) do
    FResizes := FResizes + Format('%d..%d at %d, item %d;', [Left, Right, FList.ScrollPos,
      FList.ItemControls.Width]);
end;

{ #730. The window says that it has another size: LCL sets the bounds and calls Resize at once.
  (Bounds that code sets reach Resize twice, the first time without the event.) }
procedure TControlListHandlersTest.TestOnResizeFindsTheNewLayout;

  procedure Sized(const AWhat: string; AWidth, AHeight: Integer);
  var
    now: string;
  begin
    FResizes := '';
    FList.Perform(LM_SIZE, SIZE_RESTORED or Size_SourceIsInterface,
      AWidth or (AHeight shl 16));
    AssertEquals(AWhat + ': setup', AWidth, FList.Width);
    AssertTrue(AWhat + ': setup, the event came', FResizes <> '');
    now := FResizes;
    FResizes := '';
    NoteSize(nil);
    AssertEquals(AWhat, FResizes, now);
  end;

var
  host: TPanel;
begin
  host := TPanel.Create(FForm);
  host.SetBounds(0, 0, 500, 500);
  host.ParentWindow := FForm.Handle;
  FList.Parent := host;
  FList.HandleNeeded;
  FList.ItemRect(0);
  FList.OnResize := @NoteSize;
  Sized('wider', 400, 250);
  Sized('a scroll bar comes', 400, 120);
  FList.OnResize := nil;
  FList.ScrollPos := 100;
  FList.OnResize := @NoteSize;
  Sized('scrolled to the end, and higher', 400, 200);
  Sized('the scroll bar goes', 400, 300);
  FList.OnResize := nil;
  FList.OnChangeBounds := @NoteSize;
  Sized('OnChangeBounds, which comes after it', 320, 250);
end;

procedure TControlListHandlersTest.TestAThemeWithAnotherPaddingMovesTheItems;
var
  ctl: TTyStyleController;
begin
  ctl := TTyStyleController.Create(FForm);
  ctl.LoadThemeCss('TyListBox { padding: 2px; }');
  FList.Controller := ctl;
  PaintOnce(FList);
  AssertEquals('setup', 2, FList.ItemRect(0).Left);
  ctl.LoadThemeCss('TyListBox { padding: 20px; }');
  AssertEquals('at once', 20, FList.ItemRect(0).Left);
  AssertEquals('the first one is lower as well', 20, FList.ItemRect(0).Top);
  AssertEquals('and the item is narrower', FList.ItemRect(0).Right - 20,
    FList.ItemControls.Width);
  FList.StyleOverride := 'padding: 7px';
  AssertEquals('the list''s own', 7, FList.ItemRect(0).Left);
end;

{ TControlListControllerTest }

type
  TLabelAccess = class(TTyLabel);

const
  CGreenTheme = 'TyButton { background: #00FF00; color: #00FF00; border-width: 0; }';
  CRedTheme = 'TyButton { background: #FF0000; color: #FF0000; border-width: 0; }';

procedure TControlListControllerTest.SetUp;
begin
  FForm := THostForm.CreateNew(nil);
  FA := TTyStyleController.Create(nil);
  FB := TTyStyleController.Create(nil);
  FA.LoadThemeCss(CGreenTheme);
  FB.LoadThemeCss(CRedTheme);
  FList := TTyControlList.Create(FForm);
  FList.Parent := FForm;
  FList.SetBounds(0, 0, 200, 150);
  FList.ItemHeight := 40;
  FList.ItemCount := 3;
  FButton := TTyControlListButton.Create(FForm);
  FButton.SetBounds(10, 5, 60, 30);
  FList.AddControlToItem(FButton);
  FLabel := TTyLabel.Create(FForm);
  FLabel.Left := 100;
  FLabel.Caption := 'text';
  FList.AddControlToItem(FLabel);
end;

procedure TControlListControllerTest.TearDown;
begin
  FreeAndNil(FForm);
  FreeAndNil(FA);
  FreeAndNil(FB);
end;

function TControlListControllerTest.Painted: string;
var
  b: TBitmap;
  r: TRect;
  c: TColor;
begin
  b := TBitmap.Create;
  try
    b.PixelFormat := pf24bit;
    b.SetSize(FList.Width, FList.Height);
    FList.RenderTo(b.Canvas);
    r := FList.ItemRect(1);
    c := ColorToRGB(b.Canvas.Pixels[r.Left + 40, r.Top + 20]);
  finally
    b.Free;
  end;
  Result := 'other';
  if SameRGB(c, clLime) then Result := 'green';
  if SameRGB(c, clRed) then Result := 'red';
end;

procedure TControlListControllerTest.CheckBoth(const AWhat: string;
  AController: TTyStyleController; const AColor: string);
begin
  AssertEquals(AWhat + ': the button in a row', AColor, Painted);
  AssertSame(AWhat + ': the label', AController, TLabelAccess(FLabel).ActiveController);
end;

procedure TControlListControllerTest.TestTheItemFollowsTheList;
begin
  AssertEquals('setup: the global theme is neither', 'other', Painted);
  FList.Controller := FA;
  CheckBoth('set', FA, 'green');
  AssertNull('the property stays unset', FLabel.Controller);
  AssertNull('the property stays unset', FButton.Controller);
  FList.Controller := FB;
  CheckBoth('another one', FB, 'red');
  FList.Controller := nil;
  AssertEquals('taken away', 'other', Painted);
  AssertSame('taken away: the global one', TyDefaultController,
    TLabelAccess(FLabel).ActiveController);
  FList.Controller := FA;
  FLabel := TTyLabel.Create(FForm);
  FList.AddControlToItem(FLabel);
  AssertSame('a control that comes later', FA, TLabelAccess(FLabel).ActiveController);
  FLabel.Parent := FForm;
  AssertSame('and leaves again', TyDefaultController, TLabelAccess(FLabel).ActiveController);
end;

procedure TControlListControllerTest.TestTheItemFollowsTheListsContainer;
var
  host: TTyPanel;
begin
  host := TTyPanel.Create(FForm);
  host.Parent := FForm;
  host.SetBounds(0, 0, 300, 200);
  host.Controller := FA;
  FList.Parent := host;
  CheckBoth('on a panel', FA, 'green');
  host.Controller := FB;
  CheckBoth('the panel changes', FB, 'red');
  FList.Controller := FA;
  CheckBoth('its own goes first', FA, 'green');
  FList.Controller := nil;
  CheckBoth('the panel''s again', FB, 'red');
  FList.Parent := FForm;
  AssertEquals('off the panel', 'other', Painted);
  AssertSame('off the panel: the global one', TyDefaultController,
    TLabelAccess(FLabel).ActiveController);
end;

{ Moving a plain LCL container between two themed ones tells no themed control. }
procedure TControlListControllerTest.TestTheItemFollowsThroughAPlainPanel;
var
  first, second: TTyPanel;
  outer, plain: TPanel;
begin
  first := TTyPanel.Create(FForm);
  first.Parent := FForm;
  first.Controller := FA;
  second := TTyPanel.Create(FForm);
  second.Parent := FForm;
  second.Controller := FB;
  outer := TPanel.Create(FForm);
  outer.Parent := first;
  plain := TPanel.Create(FForm);
  plain.Parent := outer;
  FList.Parent := plain;
  CheckBoth('under the first', FA, 'green');
  outer.Parent := second;
  CheckBoth('under the second', FB, 'red');
end;

procedure TControlListControllerTest.TestAFreedControllerIsLeft;
var
  host: TTyPanel;
begin
  host := TTyPanel.Create(FForm);
  host.Parent := FForm;
  host.SetBounds(0, 0, 300, 200);
  host.Controller := FB;
  FList.Parent := host;
  FList.Controller := FA;
  CheckBoth('setup', FA, 'green');
  FreeAndNil(FA);
  CheckBoth('the list''s is freed', FB, 'red');
  FreeAndNil(FB);
  AssertEquals('the panel''s is freed', 'other', Painted);
  AssertSame('the global one', TyDefaultController, TLabelAccess(FLabel).ActiveController);
end;

procedure TControlListControllerTest.TestAControlMayHaveItsOwnController;
begin
  FButton.Controller := FB;
  FList.Controller := FA;
  AssertEquals('it keeps it', 'red', Painted);
  AssertSame('the others follow the list', FA, TLabelAccess(FLabel).ActiveController);
  FButton.Controller := nil;
  FList.Invalidate;
  CheckBoth('and without one', FA, 'green');
end;

procedure TControlListControllerTest.TestAThemeChangeReachesTheItem;
var
  was: Integer;
begin
  FList.Controller := FA;
  CheckBoth('setup', FA, 'green');
  was := FLabel.Height;
  FA.LoadThemeCss(CRedTheme + ' TyLabel { font-size: 40px; }');
  CheckBoth('another theme', FA, 'red');
  AssertTrue(Format('the label has the size its text needs now: %d, was %d',
    [FLabel.Height, was]), FLabel.Height > was + 10);
end;

procedure TControlListControllerTest.TestInTheDesigner;
var
  F: THostForm;
  l: TTyControlList;
  c: TTyLabel;
begin
  F := THostForm.CreateNew(nil);
  try
    TComponentAccess(F).SetDesigning(True, True);
    l := TTyControlList.Create(F);
    l.Parent := F;
    c := TTyLabel.Create(F);
    c.Parent := l;
    AssertTrue('setup: designing', csDesigning in c.ComponentState);
    l.Controller := FA;
    AssertSame('follows', FA, TLabelAccess(c).ActiveController);
    l.Controller := FB;
    AssertSame('and changes', FB, TLabelAccess(c).ActiveController);
  finally
    F.Free;
  end;
end;

{ The list's Controller is set when the whole form was read, after the controls of the item. }
procedure TControlListControllerTest.TestReadFromAForm;
var
  F: THostForm;
  txt: TStringStream;
  bin: TMemoryStream;
begin
  F := THostForm.CreateNew(nil);
  txt := TStringStream.Create(
    'object HostForm1: THostForm'#10'  Width = 400'#10'  Height = 300'#10 +
    '  object CL: TTyControlList'#10'    Width = 300'#10'    Height = 200'#10 +
    '    Controller = Dark'#10'    ItemCount = 3'#10'    ItemHeight = 40'#10 +
    '    object Lbl: TTyLabel'#10'      Left = 10'#10'    end'#10 +
    '  end'#10 +
    '  object Dark: TTyStyleController'#10'  end'#10'end'#10);
  bin := TMemoryStream.Create;
  try
    ObjectTextToBinary(txt, bin);
    bin.Position := 0;
    bin.ReadComponent(F);
    AssertNotNull('setup: the list has it', F.CL.Controller);
    AssertSame(F.CL.Controller, TLabelAccess(F.FindComponent('Lbl') as TTyLabel).ActiveController);
  finally
    bin.Free;
    txt.Free;
    F.Free;
  end;
end;

procedure TControlListControllerTest.TestTheControlsOutliveTheList;
begin
  FList.Controller := FA;
  CheckBoth('setup', FA, 'green');
  FreeAndNil(FList);
  AssertNull('setup: the label is on nothing', FLabel.Parent);
  AssertSame('the global one', TyDefaultController, TLabelAccess(FLabel).ActiveController);
  FreeAndNil(FA);
  AssertSame('still', TyDefaultController, TLabelAccess(FLabel).ActiveController);
end;

{ TControlListRowsAloneTest }

const
  CSizes = 3;    // a list is given these, and at last the first one again, which it was made with
  CSteps = 4;

procedure TControlListRowsAloneTest.SetUp;
begin
  FForm := THostForm.CreateNew(nil);
  FClass := TShape;
  FSizesItself := False;
  FAt := Point(15, 5);
  FAlign := alNone;
  FAnchors := [akLeft, akTop];
  FOwnAnchors := False;
  FShown := True;
  FBeside := alLeft;
end;

procedure TControlListRowsAloneTest.TearDown;
begin
  FreeAndNil(FForm);
end;

function TControlListRowsAloneTest.NewList(ARows, AFirst: Integer): TTyControlList;
begin
  Result := TTyControlList.Create(FForm);
  Result.Parent := FForm;
  Result.SetBounds(0, 0, 150, 60 * ARows);   { small: these tests paint thousands of rows }
  Result.ItemHeight := 50;
  Result.ItemCount := ARows;
  FC := FClass.Create(Result);
  if FC is TTyLabel then
  begin
    TTyLabel(FC).AutoSize := False;
    FC.Caption := 'x';
  end;
  FC.SetBounds(FAt.X, FAt.Y, 30, 12);
  Result.AddControlToItem(FC);
  FC.Align := FAlign;
  if (FAlign = alNone) or FOwnAnchors then FC.Anchors := FAnchors;
  if FSizesItself then TTyLabel(FC).AutoSize := True;
  FC.Visible := FShown;
  FD := TShape.Create(Result);
  FD.SetBounds(75, 30, 20, 10);
  Result.AddControlToItem(FD);
  FD.Align := FBeside;
  FFirst := AFirst;
  Result.OnBeforeDrawItem := @Fill;
  Result.OnAfterDrawItem := @Note;
end;

procedure TControlListRowsAloneTest.Fill(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
const
  CTurns: array[0..4] of TAlign = (alTop, alRight, alLeft, alBottom, alLeft);
var
  row: Integer;
  w: string;
begin
  row := FFirst + Index;
  FStarts[row] := FC.Width;
  FC.Visible := True;
  for w in FSets.Split([' ']) do
    case w of
      'maxwidth': FC.Constraints.MaxWidth := IfThen(row = 1, 12, IfThen(row = 3, 22, 0));
      'maxheight': FC.Constraints.MaxHeight := IfThen(row = 1, 5, IfThen(row = 3, 8, 0));
      'width': FC.Width := 20 + 4 * row;
      'height': FC.Height := 10 + 3 * row;
      'low': FC.Height := 8;
      'neighbour': if row = 1 then FC.AnchorToNeighbour(akLeft, 3, FD);
      'under': if row = 1 then FC.AnchorSide[akLeft].Control := FD;
      'leasthigh': if row = 1 then FC.Constraints.MinHeight := 26;
      'first': if row = 1 then FD.Top := -5;
      'sameturn': if row = 0 then FC.Top := 3;
      'sidewards': if row = 1 then FC.Align := alLeft else FC.Align := FAlign;
      'farside': if row = 1 then FC.Anchors := [akLeft, akTop, akRight];
      'sizesitself': if row = 1 then FC.AutoSize := True;
      'left': FC.Left := 15 + 2 * row;
      'top': FC.Top := 6 + 2 * row;
      'turn': FC.Align := CTurns[row];
      'turnleft': if row > 0 then FC.Align := alLeft else FC.Align := FAlign;
      'beside': FD.Left := 25 + row;
      'font': FC.Font.Size := 6 + 7 * ((5 - row) mod 3);
      'sides':
        if row > 2 then
          FC.Align := alLeft
        else
        begin
          FC.Align := alRight;
          FC.Top := 5 + row;
        end;
      'placed':
        if row = 1 then
        begin
          FC.Align := alNone;
          FC.Top := 9;
        end;
      'raised':
        if row = 1 then
        begin
          FC.Align := alNone;
          FC.Height := 20;
          FC.Top := -8;
        end;
      'smaller': FC.Font.Size := 20 - 7 * (row mod 2);
      'leastwidth': FC.Constraints.MinWidth := 60 - 7 * row;
      'anchors':
        if row = 3 then
        begin
          FC.Align := alRight;
          FC.Anchors := [akTop, akRight, akBottom];
        end
        else
        begin
          FC.Align := FAlign;
          FC.Anchors := FAnchors;
        end;
      'narrower': if row = 1 then FC.Constraints.MaxWidth := 12;
      'least': if row = 1 then FC.Constraints.MinWidth := 26;
      'turnone': if row = 1 then FC.Align := alTop else FC.Align := FAlign;
      'hide': FC.Visible := row <> 2;
    end;
end;

procedure TControlListRowsAloneTest.Note(Sender: TObject; ACanvas: TCanvas; Index: Integer;
  ARect: TRect; AState: TOwnerDrawState);
var
  now: string;
begin
  now := '';
  if FC.Visible then
    now := Format('%d,%d %dx%d; ', [FC.Left, FC.Top, FC.Width, FC.Height]);
  FSeen[FFirst + Index] := now + Format('%d,%d %dx%d', [FD.Left, FD.Top, FD.Width, FD.Height]);
end;

function TControlListRowsAloneTest.BothAtTheRight(AList: TTyControlList): string;
var
  w, h: Integer;
begin
  w := AList.ItemControls.Width;
  h := AList.ItemControls.Height;
  Result := Format('%d,0 30x%d; %d,0 20x%d', [w - 50, h, w - 20, h]);
end;

function TControlListRowsAloneTest.Designed(AList: TTyControlList): string;
begin
  Result := Format('15,5 30x12; %d,0 20x%d', [AList.ItemControls.Width - 20,
    AList.ItemControls.Height]);
end;

procedure TControlListRowsAloneTest.Size(AList: TTyControlList; AStep: Integer);
const
  CWidths: array[0..CSizes - 1] of Integer = (150, 110, 190);
  CHeights: array[0..CSizes - 1] of Integer = (50, 50, 35);
begin
  AList.Width := CWidths[AStep mod CSizes];
  AList.ItemHeight := CHeights[AStep mod CSizes];
end;

procedure TControlListRowsAloneTest.CheckRows(const ASets: string; AScaled: Boolean);
var
  alone: array[0..CSizes - 1, 0..4] of string;
  step, row: Integer;
  l: TTyControlList;
  c, d: TControl;
begin
  FSets := ASets;
  for step := 0 to High(alone) do
    for row := 0 to 4 do
    begin
      l := NewList(1, row);
      { LCL puts a control that is held at the far side elsewhere if it is laid out for the first
        time after its parent got narrower. }
      if FOwnAnchors then PaintOnce(l);
      Size(l, step);
      PaintOnce(l);
      alone[step, row] := FSeen[row];
      l.Free;
    end;
  l := NewList(5, 0);
  c := FC;
  d := FD;
  for step := 0 to CSteps - 1 do
  begin
    Size(l, step);
    if AScaled and (step > 0) then
    begin
      FForm.AutoAdjustLayout(lapAutoAdjustForDPI, 96, 192, 0, 0);
      if Odd(step) then PaintOnce(l);
      FForm.AutoAdjustLayout(lapAutoAdjustForDPI, 192, 96, 0, 0);
    end;
    for row := 0 to 4 do FSeen[row] := '';
    l.Invalidate;
    PaintOnce(l);
    { and in another order; the last one is what the next size starts from }
    for row in [3, 0] do l.UpdateItem(row);
    PaintOnce(l);
    l.UpdateItem(1 + step mod 3);
    PaintOnce(l);
    for row := 0 to 4 do
      AssertEquals(Format('%s, size %d, row %d', [ASets, step, row]),
        alone[step mod CSizes, row], FSeen[row]);
  end;
  AssertTrue('setup', (c = FC) and (d = FD));
  l.Free;
end;

{ Whatever FC was designed as. }
procedure TControlListRowsAloneTest.CheckEveryControl(const ASets: string; AHidden: Boolean);
const
  CAnchors: array[0..3] of TAnchors = ([akLeft, akTop], [akRight, akTop],
    [akLeft, akTop, akRight], [akLeft, akTop, akRight, akBottom]);
var
  i: Integer;
  a: TAlign;
begin
  FShown := not AHidden;
  FAlign := alNone;
  for i := 0 to High(CAnchors) do
  begin
    FAnchors := CAnchors[i];
    CheckRows(ASets);
  end;
  for a in [alLeft, alRight, alBottom, alClient] do
  begin
    FAlign := a;
    CheckRows(ASets);
  end;
end;

procedure TControlListRowsAloneTest.TestAGreatestWidthAndAnotherBound;
begin
  CheckEveryControl('maxwidth height');
  CheckEveryControl('maxwidth left hide');
  CheckEveryControl('maxwidth width');
end;

procedure TControlListRowsAloneTest.TestAGreatestHeightAndAnotherBound;
begin
  CheckEveryControl('maxheight width');
  CheckEveryControl('maxwidth maxheight left top');
end;

{ The numbers themselves: rows 1 and 3 have a greatest width, the others show all 30 px. }
procedure TControlListRowsAloneTest.TestTheRowThatHasAGreatestSizeKeepsToIt;
var
  l: TTyControlList;
begin
  FBeside := alNone;
  FSets := 'maxwidth height';
  l := NewList(5, 0);
  PaintOnce(l);
  AssertEquals('row 1', '15,5 12x13; 75,30 20x10', FSeen[1]);
  AssertEquals('row 2', '15,5 30x16; 75,30 20x10', FSeen[2]);
  AssertEquals('row 3', '15,5 22x19; 75,30 20x10', FSeen[3]);
  AssertEquals('row 4', '15,5 30x22; 75,30 20x10', FSeen[4]);
  l.Invalidate;
  PaintOnce(l);
  AssertEquals('row 0', '15,5 30x10; 75,30 20x10', FSeen[0]);
end;

procedure TControlListRowsAloneTest.TestAnotherAlign;
begin
  CheckEveryControl('turn');
  CheckEveryControl('turn hide', True);
  FBeside := alTop;
  CheckEveryControl('turn');
  { held at neither side it keeps to the middle }
  FAlign := alNone;
  FAnchors := [];
  CheckRows('turn');
  CheckRows('turnone');
end;

procedure TControlListRowsAloneTest.TestAnotherAlignAndAnotherBound;
begin
  CheckEveryControl('height turn', True);
  CheckEveryControl('turn width');
  CheckEveryControl('maxwidth height turn');
  { the row that turns it sets the height it has already }
  CheckEveryControl('low turnone');
  CheckEveryControl('low turnone', True);
  { also one without an Align, if its anchors do not stretch it }
  FShown := True;
  FAlign := alNone;
  FAnchors := [akLeft, akTop];
  CheckRows('low sidewards');
  FAnchors := [akRight, akTop];
  CheckRows('low sidewards');
end;

procedure TControlListRowsAloneTest.TestAnotherAlignInOneRowOnly;
begin
  CheckEveryControl('turnone height');
  CheckEveryControl('height turnone');
end;

{ LCL scales a control by the Align it has at the moment. }
procedure TControlListRowsAloneTest.TestAnotherAlignThroughAScaledForm;
var
  a: TAlign;
  l: TTyControlList;
begin
  for a in [alNone, alLeft, alRight, alTop] do
  begin
    FAlign := a;
    CheckRows('turn', True);
    CheckRows('low turnone', True);
  end;
  { LCL has a mode in which nothing is scaled, though it says how much the heights would be }
  FAlign := alTop;
  FBeside := alNone;
  FSets := '';
  l := NewList(5, 0);
  PaintOnce(l);
  FForm.AutoAdjustLayout(lapFixedLayout, 96, 192, 0, 0);
  l.Invalidate;
  PaintOnce(l);
  CheckAll('not scaled', '0,0 146x12; 75,30 20x10');
  l.Free;
  { and at 200%, where one that is held at the far side as well is as far from it as it was made }
  FAlign := alLeft;
  FSets := 'farside';
  l := NewList(5, 0);
  PaintOnce(l);
  AssertEquals('row 1', '0,0 30x50; 75,30 20x10', FSeen[1]);
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, 96, 192, 0, 0);
  l.Invalidate;
  PaintOnce(l);
  AssertEquals('row 1, at 200%', Format('0,0 %dx100; 150,60 40x20',
    [60 + l.ItemControls.Width - 2 * 146]), FSeen[1]);
  AssertEquals('row 2, at 200%', '0,0 60x100; 150,60 40x20', FSeen[2]);
end;

{ The numbers themselves, for a control that was designed at the bottom, and hidden: beside the
  others it is as wide as it was made, not as wide as the item. }
procedure TControlListRowsAloneTest.TestAnotherAlignGivesTheAskedWidth;
var
  l: TTyControlList;
  step: Integer;
begin
  FAlign := alBottom;
  FShown := False;
  FBeside := alNone;
  FSets := 'height turn';
  l := NewList(5, 0);
  for step := 0 to CSteps - 1 do
  begin
    Size(l, step);
    l.Invalidate;
    PaintOnce(l);
    AssertEquals(Format('row 2, at the left, size %d', [step]),
      Format('0,0 30x%d; 75,30 20x10', [l.ItemHeight]), FSeen[2]);
    AssertEquals(Format('row 1, at the right, size %d', [step]),
      Format('%d,0 30x%d; 75,30 20x10', [l.ItemControls.Width - 30, l.ItemHeight]), FSeen[1]);
  end;
end;

{ LCL takes akRight from a control that comes back from alTop. }
procedure TControlListRowsAloneTest.TestAStretchedControlStretchesAgain;
var
  l: TTyControlList;
  wide: Integer;
begin
  FAnchors := [akLeft, akTop, akRight];
  FBeside := alNone;
  FSets := 'turnone';
  l := NewList(5, 0);
  wide := l.ItemControls.Width;
  FC.Width := wide - 25;
  PaintOnce(l);
  AssertEquals('row 2', Format('15,5 %dx12; 75,30 20x10', [wide - 25]), FSeen[2]);
  l.UpdateItem(1);
  PaintOnce(l);
  l.Width := l.Width + 50;
  PaintOnce(l);
  AssertEquals('row 2, wider', Format('15,5 %dx12; 75,30 20x10', [wide + 25]), FSeen[2]);
  AssertEquals('row 0, wider', FSeen[2], FSeen[0]);
  AssertEquals('and that is what row 3 finds', wide + 25, FStarts[3]);
end;

procedure TControlListRowsAloneTest.FillOnce(Sender: TObject; ACanvas: TCanvas;
  Index: Integer; ARect: TRect; AState: TOwnerDrawState);
begin
  if FSets = 'once' then FC.Align := alRight;
  if FSets = 'width once' then FC.Width := 50;
  if FSets = 'place once' then FC.Left := 20;
  if FSets = 'place once, down' then FC.Top := 10;
  if FSets = 'maxwidth once' then
  begin
    FC.Constraints.MaxWidth := 12;
    FC.Height := 14;
  end;
  FSets := '';
end;

{ LCL gives a control other bounds with another Align, so it is the row's alone: also if no other
  row sets one. }
procedure TControlListRowsAloneTest.TestAnAlignIsOneRowsOnly;
var
  l: TTyControlList;
  step, row: Integer;
begin
  FBeside := alRight;
  FSets := 'once';
  l := NewList(5, 0);
  l.OnBeforeDrawItem := @FillOnce;
  for step := 0 to CSteps - 1 do
  begin
    Size(l, step);
    l.Invalidate;
    PaintOnce(l);
    for row := Ord(step = 0) to 4 do
      AssertEquals(Format('size %d, row %d', [step, row]), Designed(l), FSeen[row]);
    if step = 0 then AssertEquals('the row that sets it', BothAtTheRight(l), FSeen[0]);
  end;
  AssertTrue('and it has the one it was designed with', FC.Align = alNone);
end;

procedure TControlListRowsAloneTest.ShowTurned(Sender: TObject; AIndex: Integer;
  AControl: TControl; var AVisible: Boolean);
begin
  if (AIndex = 1) and (AControl = FC) then FC.Align := alRight;
end;

procedure TControlListRowsAloneTest.EnableTurned(Sender: TObject; AIndex: Integer;
  AControl: TControl; var AEnabled: Boolean);
begin
  if (AIndex = 1) and (AControl = FC) then FC.Constraints.MaxWidth := 7;
end;

{ OnShowControl and OnEnableControl come while a row is painted, and when the program asks. }
procedure TControlListRowsAloneTest.TestAnAlignSetInAQuestionIsOneRowsOnly;
var
  l: TTyControlList;

  procedure Check(const AWhat: string);
  var
    row: Integer;
  begin
    l.Invalidate;
    PaintOnce(l);
    for row in [0, 2, 3, 4] do
      AssertEquals(Format('%s, row %d', [AWhat, row]), Designed(l), FSeen[row]);
  end;

begin
  FBeside := alRight;
  FSets := '';
  l := NewList(5, 0);
  l.OnShowControl := @ShowTurned;
  Check('painted');
  AssertTrue('shown', l.IsControlVisible(1, FC));
  Check('asked whether it shows');
  l.OnShowControl := nil;
  l.OnEnableControl := @EnableTurned;
  Check('painted, enabled');
  AssertTrue('enabled', l.IsControlEnabled(1, FC));
  Check('asked whether it is enabled');
  { a row asks as well: what it had set by then is still its own }
  l.OnEnableControl := nil;
  l.OnShowControl := @ShowTurned;
  FSets := 'leasthigh';
  Check('set in the row, and asked in it');
  AssertEquals('it goes back', 0, FC.Constraints.MinHeight);
  FSets := '';
  { what is set outside of both is the item's, also right before a question }
  l.OnEnableControl := nil;
  l.OnShowControl := @ShowTurned;
  FC.Constraints.MaxWidth := 9;
  l.IsControlVisible(1, FC);
  l.OnShowControl := nil;
  l.Invalidate;
  PaintOnce(l);
  AssertEquals('row 3 has the item''s', 9, FC.Width);
  AssertEquals('and the item keeps it', 9, FC.Constraints.MaxWidth);
end;

procedure TControlListRowsAloneTest.BeforeAll(Sender: TObject; ACanvas: TCanvas; ARect: TRect);
begin
  if FSets = '' then Exit;
  FSets := '';
  FC.Width := 44;
  FC.Align := alRight;
end;

{ OnBeforeDrawItems comes after the item was laid out, and before the first row. }
procedure TControlListRowsAloneTest.TestAnAlignSetBeforeTheRowsIsTheItems;
var
  l: TTyControlList;
begin
  FBeside := alNone;
  l := NewList(5, 0);
  l.OnBeforeDrawItem := nil;
  l.OnBeforeDrawItems := @BeforeAll;
  PaintOnce(l);
  CheckAll('before', '15,5 30x12; 75,30 20x10');
  FSets := 'now';
  l.Invalidate;
  PaintOnce(l);
  CheckAll('set', '102,0 44x50; 75,30 20x10');
  l.Width := 160;
  l.Invalidate;
  PaintOnce(l);
  CheckAll('and wider', '112,0 44x50; 75,30 20x10');
end;

{ And what the application sets between two paintings is the item's: every row has it. }
procedure TControlListRowsAloneTest.TestAnAlignSetOutsideTheRows;
var
  l: TTyControlList;
  step, row: Integer;
begin
  FBeside := alRight;
  FSets := 'turn';
  l := NewList(5, 0);
  PaintOnce(l);
  l.OnBeforeDrawItem := nil;
  FC.Align := alRight;
  for step := 0 to CSteps - 1 do
  begin
    Size(l, step);
    l.Invalidate;
    PaintOnce(l);
    for row := 0 to 4 do
      AssertEquals(Format('size %d, row %d', [step, row]), BothAtTheRight(l), FSeen[row]);
  end;
  { rows that turn it, and one that turns it back }
  l.OnBeforeDrawItem := @Fill;
  FAlign := alRight;
  FSets := 'turnone';
  for step := 0 to CSteps - 1 do
  begin
    Size(l, step);
    l.Invalidate;
    PaintOnce(l);
    for row := 2 to 4 do
      AssertEquals(Format('turned back, size %d, row %d', [step, row]), BothAtTheRight(l),
        FSeen[row]);
  end;
end;

procedure TControlListRowsAloneTest.CheckAll(const AWhat, ARow: string);
var
  row: Integer;
begin
  for row := 0 to 4 do
    AssertEquals(Format('%s, row %d', [AWhat, row]), ARow, FSeen[row]);
end;

{ With all that the row set of the control. }
procedure TControlListRowsAloneTest.TestAGreatestWidthIsOneRowsOnly;
var
  l: TTyControlList;
begin
  FBeside := alNone;
  FSets := 'maxwidth once';
  l := NewList(5, 0);
  l.OnBeforeDrawItem := @FillOnce;
  PaintOnce(l);
  AssertEquals('the row that sets it', '15,5 12x14; 75,30 20x10', FSeen[0]);
  l.UpdateItem(0);
  PaintOnce(l);
  CheckAll('the others', '15,5 30x12; 75,30 20x10');
end;

{ But a bound alone, set in whichever row, is the control's from then on. }
procedure TControlListRowsAloneTest.TestAPlaceThatIsSetOnceStays;
var
  l: TTyControlList;
begin
  FAnchors := [akTop, akRight];
  FBeside := alNone;
  FSets := 'place once';
  l := NewList(5, 0);
  l.OnBeforeDrawItem := @FillOnce;
  PaintOnce(l);
  CheckAll('set', '20,5 30x12; 75,30 20x10');
  Size(l, 2);
  PaintOnce(l);
  CheckAll('wider', '60,5 30x12; 75,30 20x10');
  l.Free;
  { and at the bottom }
  FAnchors := [akLeft, akBottom];
  FSets := 'place once, down';
  l := NewList(5, 0);
  l.OnBeforeDrawItem := @FillOnce;
  PaintOnce(l);
  CheckAll('set', '15,10 30x12; 75,30 20x10');
  l.ItemHeight := 40;
  PaintOnce(l);
  CheckAll('lower', '15,0 30x12; 75,30 20x10');
end;

{ Between two paintings nothing is a row's: as on a panel, the control has the width it was left
  when another bound was set, and keeps it. }
procedure TControlListRowsAloneTest.TestAGreatestWidthSetOutsideTheRows;
var
  l: TTyControlList;
  painted: Int64;
begin
  FBeside := alNone;
  l := NewList(5, 0);
  l.OnBeforeDrawItem := nil;
  PaintOnce(l);
  FC.Constraints.MaxWidth := 12;
  FC.Height := 14;
  l.Invalidate;
  PaintOnce(l);
  CheckAll('set', '15,5 12x14; 75,30 20x10');
  FC.Constraints.MaxWidth := 0;
  Size(l, 2);
  PaintOnce(l);
  CheckAll('and none', '15,5 12x14; 75,30 20x10');
  { one that no other bound was set with: every row has it, so they are all alike }
  FC.Constraints.MaxWidth := 8;
  l.Invalidate;
  PaintOnce(l);
  CheckAll('all of them', '15,5 8x14; 75,30 20x10');
  l.Invalidate;
  painted := l.RenderedItemCount;
  AssertTrue('shown', l.IsControlVisible(4, FC));
  AssertEquals('no row is painted for that answer', painted, l.RenderedItemCount);
end;

{ The same for an Align: LCL gives the control the width it has at the moment, if another bound was
  set just before. }
procedure TControlListRowsAloneTest.TestAnAlignOutsideTheRowsIsAsOnAPanel;
var
  l: TTyControlList;
begin
  FAlign := alBottom;
  FBeside := alNone;
  l := NewList(5, 0);
  l.OnBeforeDrawItem := nil;
  PaintOnce(l);
  FC.Height := 8;
  l.Invalidate;
  PaintOnce(l);
  FC.Align := alLeft;
  l.Invalidate;
  PaintOnce(l);
  CheckAll('', '0,0 146x50; 75,30 20x10');
  l.Free;
  { the same if it was a row that set the other one }
  FSets := 'low';
  l := NewList(5, 0);
  PaintOnce(l);
  l.OnBeforeDrawItem := nil;
  FC.Align := alLeft;
  l.Invalidate;
  PaintOnce(l);
  CheckAll('after a row', '0,0 146x50; 75,30 20x10');
  l.Free;
  { and it is the last row that counts }
  FSets := 'height';
  l := NewList(5, 0);
  PaintOnce(l);
  l.OnBeforeDrawItem := nil;
  FC.Align := alTop;
  l.Invalidate;
  PaintOnce(l);
  CheckAll('after rows of different heights', '0,0 146x22; 75,30 20x10');
end;

{ No row sets anything here. A control that is held at both sides ends as far from the item's edge
  as when it was put there, and what is set later goes from where it is. }
procedure TControlListRowsAloneTest.TestAnchorsOutsideTheRowsAreAsOnAPanel;
var
  l: TTyControlList;

  procedure Check(const AWhat, ARow: string);
  begin
    l.Invalidate;
    PaintOnce(l);
    CheckAll(AWhat, ARow + '; 75,30 20x10');
  end;

begin
  FBeside := alNone;
  FAnchors := [akLeft, akTop, akRight];
  l := NewList(5, 0);
  l.OnBeforeDrawItem := nil;
  FC.SetBounds(10, 5, 100, 12);
  Check('made', '10,5 100x12');
  FC.Align := alLeft;
  Check('at the left', '0,0 110x50');
  l.Width := 110;
  Check('narrower', '0,0 70x50');
  FC.Width := 60;
  Check('its Width set', '0,0 60x50');
  l.Free;
  l := NewList(5, 0);
  l.OnBeforeDrawItem := nil;
  FC.SetBounds(10, 5, 100, 12);
  Check('made', '10,5 100x12');
  l.Width := 200;
  Check('wider', '10,5 150x12');
  FC.Top := 20;
  Check('its Top set', '10,20 150x12');
  FC.Anchors := [akLeft, akTop];
  Check('not held at the right any more', '10,20 150x12');
end;

{ One it was designed with is scaled with the form, and the rows find the control as wide as that
  whichever width a row has left it. }
procedure TControlListRowsAloneTest.TestAGreatestWidthAtRestIsScaled;
var
  l: TTyControlList;
begin
  FSets := '';
  l := NewList(5, 0);
  FC.Constraints.MaxWidth := 20;
  PaintOnce(l);
  AssertEquals('at 100%', 20, FStarts[3]);
  FSets := 'narrower';
  l.UpdateItem(1);
  PaintOnce(l);
  FForm.AutoAdjustLayout(lapAutoAdjustForDPI, 96, 192, 0, 0);
  l.Width := l.Width + 10;
  PaintOnce(l);
  AssertEquals('at 200%', 40, FStarts[1]);
end;

{ LCL raises a greatest width when it is given a least one above it, and the other way round. }
procedure TControlListRowsAloneTest.TestTheLimitsComeBackAsTheyWere;
var
  l: TTyControlList;

  procedure Check(const ASets: string; ALeast, AMost, AWidth, AInRow1: Integer);
  begin
    FC.Constraints.MaxWidth := 0;
    FC.Constraints.MinWidth := ALeast;
    FC.Constraints.MaxWidth := AMost;
    FSets := ASets;
    l.Invalidate;
    PaintOnce(l);
    AssertEquals(ASets + ', row 1', Format('15,5 %dx12; 75,30 20x10', [AInRow1]), FSeen[1]);
    AssertEquals(ASets + ', row 2', Format('15,5 %dx12; 75,30 20x10', [AWidth]), FSeen[2]);
    AssertEquals(ASets + ', the least', ALeast, FC.Constraints.MinWidth);
    AssertEquals(ASets + ', the greatest', AMost, FC.Constraints.MaxWidth);
  end;

begin
  FBeside := alNone;
  FSets := '';
  l := NewList(5, 0);
  Check('least', 0, 20, 20, 26);
  Check('narrower', 40, 0, 40, 12);
  Check('narrower', 40, 50, 40, 12);
  FC.Constraints.MinWidth := 0;
  FSets := 'leasthigh';
  l.Invalidate;
  PaintOnce(l);
  AssertEquals('higher in row 1', '15,5 30x26; 75,30 20x10', FSeen[1]);
  AssertEquals('and not in row 2', '15,5 30x12; 75,30 20x10', FSeen[2]);
end;

procedure TControlListRowsAloneTest.TestANeighbourOrAnAutoSizeIsOneRowsOnly;
var
  l: TTyControlList;
begin
  FBeside := alNone;
  FSets := 'neighbour';
  l := NewList(5, 0);
  PaintOnce(l);
  AssertEquals('beside the other one', '98,5 30x12; 75,30 20x10', FSeen[1]);
  AssertEquals('the row after it', '15,5 30x12; 75,30 20x10', FSeen[2]);
  AssertTrue('no neighbour', FC.AnchorSide[akLeft].Control = nil);
  AssertTrue('and no side of one', FC.AnchorSide[akLeft].Side = asrTop);
  l.Free;
  FSets := 'under';
  l := NewList(5, 0);
  PaintOnce(l);
  AssertEquals('under the other one', '75,5 30x12; 75,30 20x10', FSeen[1]);
  AssertEquals('the row after that', '15,5 30x12; 75,30 20x10', FSeen[2]);
  l.Free;
  FClass := TTyLabel;
  FSets := 'sizesitself';
  l := NewList(5, 0);
  PaintOnce(l);
  AssertTrue('as wide as its text', FSeen[1] <> FSeen[0]);
  AssertEquals('the row after that', FSeen[0], FSeen[2]);
  AssertFalse('it does not size itself', FC.AutoSize);
end;

procedure TControlListRowsAloneTest.FillAndFree(Sender: TObject; ACanvas: TCanvas;
  Index: Integer; ARect: TRect; AState: TOwnerDrawState);
begin
  if Index <> 1 then Exit;
  FD.Align := alNone;
  FreeAndNil(FC);
end;

{ It was the neighbour of one that goes back. }
procedure TControlListRowsAloneTest.TestAControlThatARowFrees;
var
  l: TTyControlList;
begin
  FBeside := alNone;
  l := NewList(5, 0);
  l.OnBeforeDrawItem := @FillAndFree;
  l.OnAfterDrawItem := nil;
  FD.AnchorToNeighbour(akLeft, 3, FC);
  FD.Align := alTop;
  FD.Anchors := [akLeft, akTop];
  FD.AnchorSide[akBottom].Control := FC;
  PaintOnce(l);
  AssertTrue('setup: it is freed', FC = nil);
  AssertTrue('the other one has its Align back', FD.Align = alTop);
  AssertTrue('and no neighbour', FD.AnchorSide[akBottom].Control = nil);
  l.Invalidate;
  PaintOnce(l);
end;

{ FC stands before FD, though it was put farther from the side than FD stands now. }
procedure TControlListRowsAloneTest.TestNeighboursKeepTheirOrder;
begin
  FAt := Point(40, 20);
  FAlign := alLeft;
  CheckRows('turnone');
  AssertEquals('row 0', '0,0 30x50; 30,0 20x50', FSeen[0]);
  FBeside := alRight;
  FAlign := alRight;
  FAt := Point(100, 20);
  CheckRows('turnone');
  FAt := Point(15, 5);
  CheckRows('turnone', True);
  FAt := Point(40, 20);
  FBeside := alTop;
  FAlign := alTop;
  CheckRows('turn');
  CheckRows('turn height');
  { FD is sent to a place that is between those FC was made at and has at the right }
  FAt := Point(15, 5);
  FAlign := alRight;
  FBeside := alLeft;
  CheckRows('turnleft beside');
end;

{ One control goes back, and the other one was put before it for good, by its Top alone. }
procedure TControlListRowsAloneTest.TestATurnThatABoundGivesStays;
var
  l: TTyControlList;
begin
  FAlign := alTop;
  FBeside := alTop;
  FSets := 'sameturn leasthigh first';   { row 0 gives FC its turn anew, and it is the same }
  l := NewList(5, 0);
  PaintOnce(l);
  AssertEquals('row 0', '0,0 146x12; 0,12 146x10', FSeen[0]);
  AssertEquals('row 1', '0,10 146x26; 0,0 146x10', FSeen[1]);
  AssertEquals('row 2', '0,10 146x12; 0,0 146x10', FSeen[2]);
end;

{ LCL replaces only Anchors that go with an Align, and so does the list. }
procedure TControlListRowsAloneTest.TestAnchorsThatARowSetsAreItsOwn;
begin
  FAnchors := [akLeft, akTop, akRight];
  FBeside := alNone;
  CheckRows('maxwidth anchors');
  CheckRows('anchors');
  AssertEquals('row 3 is as wide as it was made', '116,0 30x50; 75,30 20x10', FSeen[3]);
end;

{ The LCL's own label says that it sizes itself, but does so only on a control with a window. }
procedure TControlListRowsAloneTest.TestALabelOfTheLclKeepsItsWidth;
begin
  FClass := TLabel;
  CheckEveryControl('maxwidth maxheight left');
  CheckEveryControl('top turn');
  CheckEveryControl('turnone');
end;

{ An aligned control may be held at the far side too, and LCL measures that from the bounds it has
  noted: not from where it stands beside another one when a bound is set. }
procedure TControlListRowsAloneTest.TestAnAlignedControlHeldAtTheFarSide;
var
  l: TTyControlList;
  row: Integer;
  first: string;
begin
  FOwnAnchors := True;
  FAt := Point(100, 5);
  FAlign := alLeft;
  FAnchors := [akLeft, akTop, akRight];
  CheckRows('height');
  CheckRows('width');
  FBeside := alTop;
  FAt := Point(15, 35);
  FAlign := alTop;
  FAnchors := [akLeft, akTop, akBottom];
  CheckRows('width');
  CheckRows('height');
  { set between two paintings, it is where LCL has it in every row }
  FAt := Point(100, 5);
  FAlign := alLeft;
  FAnchors := [akLeft, akTop, akRight];
  FBeside := alLeft;
  FSets := '';
  l := NewList(5, 0);
  PaintOnce(l);
  FC.Width := 50;
  for row := 0 to 2 do
  begin
    l.Invalidate;
    PaintOnce(l);
    if row = 0 then first := FSeen[0];
    CheckAll('set outside the rows', first);
  end;
  l.Free;
  { a width that is set once ends as far from the item's edge as it did then }
  FSets := 'width once';
  l := NewList(5, 0);
  l.OnBeforeDrawItem := @FillOnce;
  PaintOnce(l);
  CheckAll('set once', '20,0 50x50; 0,0 20x50');
  Size(l, 2);
  PaintOnce(l);
  CheckAll('and 40 px wider', '20,0 90x35; 0,0 20x35');
end;

{ A TTyLabel is never lower than its text, and at the bottom it grows upwards. }
procedure TControlListRowsAloneTest.TestALabelThatNeedsMoreIsNotMoved;
var
  l: TTyControlList;
begin
  FClass := TTyLabel;
  FAnchors := [akRight, akBottom];
  CheckRows('font turn');
  CheckRows('font top turn');
  CheckRows('smaller turnone');
  { but a row that puts it somewhere has it there }
  FAlign := alTop;
  FBeside := alNone;
  FSets := 'placed';
  l := NewList(5, 0);
  PaintOnce(l);
  AssertEquals('where row 1 puts it', '15,9 30x', Copy(FSeen[1], 1, 8));
  l.Free;
  { as any control, if it ends where it did before }
  FClass := TShape;
  FSets := 'raised';
  l := NewList(5, 0);
  PaintOnce(l);
  AssertEquals('setup', '0,0 146x12; 75,30 20x10', FSeen[0]);
  AssertEquals('raised in row 1', '15,-8 30x20; 75,30 20x10', FSeen[1]);
  l.Free;
  FClass := TTyLabel;
  FAlign := alNone;
  FBeside := alLeft;
  { one that sizes itself has the width of its text at one side, and at another the one it was
    given }
  FSizesItself := True;
  FAnchors := [akTop, akRight];
  CheckRows('left turn');
  CheckRows('sides');
  FClass := TShape;
  FSizesItself := False;
  CheckRows('leastwidth turn');
end;

procedure TControlListButtonOnTitleBarTest.TestAToolButtonTakesTheInkOfWhatItIsOn;
var
  form: TForm;
  ctl: TTyStyleController;
  bar: TTyTitleBar;
  panel: TTyPanel;
  btn: TTyControlListButton;

  { How many pixels of the caption are in the ink AInk. }
  function Ink(AInk: TColor): Integer;
  var
    bmp: TBitmap;
    pic: TBGRABitmap;
    p: TBGRAPixel;
    x, y: Integer;
  begin
    Result := 0;
    bmp := TBitmap.Create;
    try
      bmp.PixelFormat := pf32bit;
      bmp.SetSize(100, 40);
      btn.RenderTo(bmp.Canvas, Rect(0, 0, 100, 40), 96);
      pic := TBGRABitmap.Create(bmp);
      try
        for y := 0 to 39 do
          for x := 0 to 99 do
          begin
            p := pic.GetPixel(x, y);
            if Abs(p.red - Red(AInk)) + Abs(p.green - Green(AInk)) + Abs(p.blue - Blue(AInk)) < 45 then
              Inc(Result);
          end;
      finally
        pic.Free;
      end;
    finally
      bmp.Free;
    end;
  end;

const
  cOwn = TColor($101010);
  cBars = TColor($00E0F0);     // #F0E000
begin
  form := TForm.CreateNew(nil);
  try
    ctl := TTyStyleController.Create(form);
    ctl.LoadThemeCss('TyTitleBar { background: #204080; } TyPanel { background: #FFFFFF; } '
      + 'TyButton { background: #FFFFFF; color: #A00000; border-width: 0px; font-size: 18; '
      + 'font-weight: 700; } TyButton.ghost { background: transparent; color: #101010; } '
      + 'TyButton.on-titlebar-bare { color: #F0E000; }');
    bar := TTyTitleBar.Create(form);
    bar.Controller := ctl;
    bar.Parent := form;
    panel := TTyPanel.Create(form);
    panel.Controller := ctl;
    panel.Parent := bar;
    btn := TTyControlListButton.Create(form);
    btn.Controller := ctl;
    btn.Style := clbsToolButton;
    btn.Caption := 'MM';
    btn.SetBounds(0, 0, 100, 40);
    btn.Font.PixelsPerInch := 96;
    btn.Parent := bar;
    AssertTrue('on the bar', Ink(cBars) > 20);
    AssertEquals('on the bar, not its own', 0, Ink(cOwn));
    btn.Parent := panel;
    AssertTrue('in a panel with a face', Ink(cOwn) > 20);
    btn.Parent := form;
    AssertTrue('on the form', Ink(cOwn) > 20);
    btn.Font.Color := $00A000;
    AssertTrue('its Font', Ink($00A000) > 20);
    btn.StyleOverride := 'color: #F0E000';
    AssertTrue('its StyleOverride', Ink(cBars) > 20);
  finally
    form.Free;
  end;
end;

initialization
  RegisterTest(TControlListButtonOnTitleBarTest);
  RegisterClasses([TTyControlList, TTyControlListButton, TTyLabel, TShape,
    TTyStyleController]);
  RegisterTest(TControlListTest);
  RegisterTest(TControlListAnchorTest);
  RegisterTest(TControlListRowLayoutTest);
  RegisterTest(TControlListRowsApartTest);
  RegisterTest(TControlListHandlersTest);
  RegisterTest(TControlListControllerTest);
  RegisterTest(TControlListRowsAloneTest);

end.
