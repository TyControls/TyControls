unit tyControls.DB.Common;
{$mode objfpc}{$H+}
{ What every data-aware control in tycontrols_db shares.

  TFieldDataLink, TDBLookup and ChangeDataSource sit in the interface of LCL's DBCtrls and are the
  same in Lazarus 3.0 and 4.4, so the controls build on them. Their data link, TTyDBFieldLink, is
  LCL's with one thing more: it knows which record a change was made on. What LCL keeps to itself
  is here, and so are the few steps every control takes the same way (the controls derive from
  different base controls, so they cannot share a class). }
interface

uses
  Types, DB, DBCtrls;

{ May the user change AField through a control? Not when it is nil, computed (a calculated
  field, or one flagged Calculated), an auto-increment counter or a lookup field. The same
  answer as LCL's FieldIsEditable, which DBCtrls keeps in its implementation section -- except
  that a calculated field is recognised by its FieldKind: FCL never sets the Calculated flag
  itself, so LCL's test lets every fkCalculated field through. }
function TyFieldIsEditable(AField: TField): Boolean;
{ May AKey be typed into AField: editable, and a character the field takes (a letter is not a
  digit of an integer field). LCL's FieldCanAcceptKey. }
function TyFieldCanAcceptKey(AField: TField; AKey: Char): Boolean;

type
  TTyDBLoadedKind = (lvNone, lvText, lvNumber, lvBool, lvIndex, lvDate);

  { The value a control showed when DataChange last loaded it, kept per kind, so "did the
    user change it" is a comparison and not a guess from OnChange -- which every control here
    fires on loads too, and the numeric edits fire again on focus changes when they reformat.
    The zero value (lvNone) is "nothing loaded yet". }
  TTyDBLoadedValue = record
    Kind: TTyDBLoadedKind;
    Text: string;
    Number: Double;
    Bool: Boolean;
    Index: Integer;
    Date: TDateTime;
    IsNull: Boolean;
  end;

function TyDBLoadedText(const AText: string): TTyDBLoadedValue;
function TyDBLoadedNumber(AValue: Double; AIsNull: Boolean): TTyDBLoadedValue;
function TyDBLoadedIndex(AIndex: Integer): TTyDBLoadedValue;
{ A date, or NULL (AValue is then ignored, so two NULLs compare equal). }
function TyDBLoadedDate(AValue: TDateTime; AIsNull: Boolean): TTyDBLoadedValue;

{ ALink.Active, and there is an open dataset. A data source tells its links one after the other
  that the dataset is gone or closed, and until then ALink.Active says what was. }
function TyDBHasData(ALink: TDataLink): Boolean;
{ #784. TDataLink lets its window go past the last record there is: when it gets longer, or records
  go, it moves up by one. Its rows past the end have what is left of other records. This moves it up
  as far as it takes to be full, or to the first record. }
procedure TyDBFillWindow(ALink: TDataLink);

{ Are A and B bookmarks of the same record? A dataset may write the same place another way, and
  CompareBookmarks knows. But it takes two bookmarks which are still good, and the record of one
  may be gone. TBufDataset (and TSQLQuery, which is one) would follow a pointer to it then. It
  writes a place in one way only, so there the bytes tell. AAsk False: no other dataset is asked,
  either. A is the one whose record is there: TSqlite3Dataset looks into that, and not into B's. }
function TyDBSameBookmark(ADataSet: TDataSet; const A, B: TBookmark; AAsk: Boolean): Boolean;
{ Does ADataSet, which is browsed, say of a bookmark whether it has a record? One that says no even to
  that of the record it is on does not: TDataSet's own answer, which TDbf leaves at that, and
  TJSONDataSet's (#781). }
function TyDBTellsValid(ADataSet: TDataSet): Boolean;
{ Goes to the record of ABookmark, to look at it and go back: without the scroll events. False when
  that is not there: some datasets raise then, some stay where they are, or go elsewhere. }
function TyDBGoTo(ADataSet: TDataSet; const ABookmark: TBookmark): Boolean;
{ --- A text goes to the record it was typed for, or nowhere (#757, #761). ---

  A dataset tells its controls when it goes to another record, but not while they are disabled
  (DisableControls), nor during a block read; and then it tells one after the other. A text typed
  before that would go to the record that is current when the edit ends. So a control notes the
  record, and asks before it writes. }
type
  { The record a dataset was on. }
  TTyDBRecordMark = record
    { Inserted, and not posted yet. }
    IsNew: Boolean;
    { Its bookmark, nil when it has none; a new record has at most that of the one it was put
      before. }
    Place: TBookmark;
    { How many records there were; -1: only the two above were noted. }
    Count: Integer;
    { What it held, blobs aside: each value with a #0 after it. }
    Values: string;
    { What it held when the changes were last applied, if that is known and was something else.
      TyDBNoteRecord looks it up. }
    Applied: string;
  end;
  TTyDBRecordMarks = array of TTyDBRecordMark;

{ The record ADataSet is on. AOnlyPlace: IsNew and Place, which cost next to nothing. }
function TyDBMarkRecord(ADataSet: TDataSet; AOnlyPlace: Boolean = False): TTyDBRecordMark;
{ Is ADataSet on the record AMark is of? ASure: it has told of no move since, and could have. Then it
  is, but another control may have heard of a move first.
  Otherwise it is False for a record without a bookmark, which cannot be told from another.

  A bookmark may be just a place in the table, where the next record is once one was deleted: with
  fewer records than there were, what the record holds has to be the same, too.

  A new record is taken for the same one as long as nothing speaks against it: fewer records,
  another place, or other values in it while nobody has written any. More records are no move by
  themselves: others may add some to a shared table, and a query reads them in packets. Then a
  value that is gone speaks against it, too; one that is another does not, as a button that saves
  may write some of its own before it ends the edit, and must not lose the text for that. One that
  was posted and is in edit again is known by what was in it, as long as nothing was added.

  So a new record is mistaken for one that was put in its place, after a Cancel or a Post, with the
  same values, or that has been written to already (after a Post: in every field in which the first
  one had something). }
function TyDBIsMarkedRecord(ADataSet: TDataSet; const AMark: TTyDBRecordMark;
  ASure: Boolean): Boolean;
{ Has the record ADataSet is on the first of the values AMark was taken with, AExcept's left out?
  That is the key as a rule. False when there was none. }
function TyDBHasFirstValueOf(ADataSet: TDataSet; const AMark: TTyDBRecordMark; AExcept: TField):
  Boolean;
{ --- A record that was marked, and may be gone (#775, #781, #785). ---

  The bookmark of a record may be that of another one by now. It may be a place in the table, where
  the next record is after one was deleted; or the address of the record, as TBufDataset's is, and a
  new one can get the memory of one that was cancelled or applied, or all of them after Close. }

{ The record ADataSet is on, to be known by TyDBIsSameRecord. }
function TyDBNoteRecord(ADataSet: TDataSet): TTyDBRecordMark;
{ ADataSet is on a record with the bookmark of AMark. Is it the same one? It has to hold what it held
  when it was noted, or when the changes were last applied; or it was changed, and held that before.
  What the server writes may differ. Two records that hold the same are not told apart. }
function TyDBIsSameRecord(ADataSet: TDataSet; const AMark: TTyDBRecordMark): Boolean;
{ Is the record of AMark there? ADataSet, which is browsed, goes to its place and back (TyDBGoTo). }
function TyDBHasRecord(ADataSet: TDataSet; const AMark: TTyDBRecordMark): Boolean;
{ Which of the bookmarks of AMarks have no record any more? BookmarkValid tells, but TBufDataset's
  says yes to all, also to that of a record which was cancelled, or deleted, and is not there to go
  to. Of that one the records are looked through: no move, no event, and none is fetched.
  A dataset that does not tell is made to go there, and back, but not while a record is being
  edited: then none is gone. }
function TyDBGoneRecords(ADataSet: TDataSet; const AMarks: array of TTyDBRecordMark):
  TBooleanDynArray;
{ ADataSet, a TBufDataset, has deleted the record of AMark. Is that still to be applied? If not, all
  that was changed was applied, or cancelled, and there may be new records where others were. }
function TyDBDeletionWaits(ADataSet: TDataSet; const AMark: TTyDBRecordMark): Boolean;

{ --- The user goes to a record he sees (#788). ---

  He goes so many rows on from the current one. If that is new, or in edit, the dataset drops or posts
  it before it moves, and the rows are others then: a new one that nobody has typed into is gone, and
  one that is posted may go to another place, as in a sorted table. So they are counted without the
  one that is dropped. But that is not always enough: TDbf goes to its first record when a new one is
  cancelled, and a handler may do anything. So the record he goes to is noted before all that begins,
  and if the dataset is on another one in the end it is made to go there. }
type
  TTyDBGoal = record
    Rows: Integer;
    { How many less it is when the current record is new and is dropped. }
    Less: Integer;
    { The record in that row. No Place: the row is not in the window, or nothing is to be dropped or
      posted, or the dataset has no bookmarks. }
    Mark: TTyDBRecordMark;
  end;
  PTyDBGoal = ^TTyDBGoal;

{ ARows rows on from the record ALink is on, as the rows are now. }
function TyDBNoteGoal(ALink: TDataLink; ARows: Integer): TTyDBGoal;
{ Drops or posts, and goes there; it stays when that raises. A handler may prevent it, or go on from
  there: ask TyDBIsAtGoal. True: the dataset has moved, and not just dropped the record. }
function TyDBReachGoal(ALink: TDataLink; const AGoal: TTyDBGoal): Boolean;
{ Is it on the record that was noted? False when none was. }
function TyDBIsAtGoal(ALink: TDataLink; const AGoal: TTyDBGoal): Boolean;

{ #793. The number of the record ALink is on, as RecNo, for a scroll bar. Most datasets have none for a
  new record, and it is 0 there. That record gets the number of the one below it, which it is put
  before, and one past the last when it is appended. 0 when the dataset has no numbers. }
function TyDBRecordNumber(ALink: TDataLink): Integer;

type
  { The link of a control that edits one field: LCL's, which knows the record its control shows.
    What the user changed goes to that record, or nowhere (UpdateData). }
  TTyDBFieldLink = class(TFieldDataLink)
  private
    { The record the control shows, noted while that is in edit, and what the field holds there;
      from the first change on (FChanging) the record that change was made on. }
    FMark: TTyDBRecordMark;
    FMarkValue: string;
    FChanging: Boolean;
    function FieldIsGone: Boolean;
    function FieldValue: string;
    procedure MarkShown;
  protected
    procedure EditingChanged; override;
    procedure RecordChanged(AField: TField); override;
    procedure UpdateData; override;
  public
    { LCL's Reset is not virtual: this one is for the control itself, whose link has this type. }
    procedure Reset;
    { The user is about to change the value, or just has: LCL's Edit, and the record is noted.
      While the controls are disabled it does not put the dataset in edit, which the link would
      not be told; and it is False when the dataset has gone to another record than the one that
      is shown. }
    function BeginChange: Boolean;
    { Is the dataset on the record the change was made on? }
    function IsOnItsRecord: Boolean;
  end;

{ The user changed the control's value: put the dataset in dsEdit and mark the link modified,
  so UpdateData writes it back (on EditingDone, on leaving the control, or on a Post made
  elsewhere). When the dataset cannot be edited -- the control or the field is read-only,
  AutoEdit is off and nobody is editing -- the control goes back to the field's value. So it
  does for a field TyFieldIsEditable turns down that the link would still start editing: FCL's
  CanModify lets an auto-increment counter and a data field flagged Calculated through (a
  lookup field is the link's to judge, by its key fields, and a lookup control writes those).
  That is how a paste, a cut, an undo or an IME commit -- which no key gate sees -- is refused.

  AInUserEdit is the control's flag for "this is the user's change, keep it": TDataSet.Edit
  announces deRecordChange, which reaches the control as DataChange, and a DataChange that
  reloaded the field there would throw away the very change that asked for the edit. Every
  control's DataChange returns at once while it is set. (LCL's TDBEdit unhooks OnDataChange
  around its clipboard edits for the same reason.) }
procedure TyDBUserChanged(ALink: TFieldDataLink; var AInUserEdit: Boolean);
{ About to let the user change the value (an erasing key, a step): True when the field is one a
  control may change and the dataset is now in dsEdit. A control asks BEFORE it changes, the way
  LCL's TDBEdit does, and drops the gesture when the answer is False; what it cannot ask for in
  advance ends in TyDBUserChanged.

  AInUserEdit is held here too. The control still shows the field, so the reload TDataSet.Edit
  sets off would show the same value -- but it would show it through the control's setter,
  which puts the caret at the end and drops the selection the key is about to replace (a
  masked edit rebuilds its whole text). }
function TyDBEditAllowed(ALink: TFieldDataLink; var AInUserEdit: Boolean): Boolean;
{ Could the user start an edit through ALink now, without starting one: the link may change
  the field (CanModify), and AutoEdit is on or the record is in edit already. What a control
  that turns itself read-only (the rating, the date-time picker) shows. A data source does
  not tell anyone that its AutoEdit changed, so such a control asks again as a gesture
  begins. }
function TyDBEditCanBegin(ALink: TFieldDataLink): Boolean;
{ The same for a typed character: the field takes it (TyFieldCanAcceptKey) and editing could
  begin. AKey is one UTF-8 character; anything longer than a byte is checked as #255, LCL's
  stand-in for "some non-ASCII character". }
function TyDBKeyAllowed(ALink: TFieldDataLink; const AKey: string;
  var AInUserEdit: Boolean): Boolean;
{ The user picked a value in a choice (a check box, a switch, a radio group, a segmented
  control, a rating, a lookup list): TyDBUserChanged, and then the value goes into the record
  at once, as LCL's TDBCheckBox and TDBLookupListBox write theirs. A choice has no half-typed
  state to wait for, and the control that took it -- a radio group's child button -- is not
  always the one that later gets EditingDone or loses focus. }
procedure TyDBChoiceChanged(ALink: TFieldDataLink; var AInUserEdit: Boolean);

{ ValueChecked / ValueUnchecked: words separated by ';'. Does the list hold AText (spaces
  around a word ignored, case ignored, as LCL's TDBCheckBox matches)? An empty word matches
  nothing, so an empty field is neither checked nor unchecked. }
function TyDBWordListHas(const AWords, AText: string): Boolean;
{ The word a choice writes back: the first in the list, trimmed. }
function TyDBFirstWord(const AWords: string): string;

{ A number field's value, read and written as the number it is -- never through Text, whose
  form follows the locale's DecimalSeparator while the controls always show a '.'. Integer
  fields go through AsLargeInt (the value is rounded on the way in), currency and BCD fields
  through AsCurrency, everything else through AsFloat. }
function TyDBReadNumber(AField: TField): Double;
procedure TyDBWriteNumber(AField: TField; AValue: Double);
{ #529. The number AField holds once AValue is written: for a field of whole numbers AValue
  rounded half away from zero (2.5 -> 3, -2.5 -> -3), as a number shown with fixed places
  rounds; AValue itself for any other field. The number edits write this and show it, so what
  is shown is what is stored. }
function TyDBStoredNumber(AField: TField; AValue: Double): Double;

implementation

uses
  Classes, SysUtils, Math, BufDataset, DynHashArray, LazUTF8;

type
  TDataSetAccess = class(TDataSet);
  TDataLinkAccess = class(TDataLink);
  TBufDatasetAccess = class(TCustomBufDataset);

function TyFieldIsEditable(AField: TField): Boolean;
begin
  Result := (AField <> nil) and (AField.FieldKind <> fkCalculated) and not AField.Calculated
    and (AField.DataType <> ftAutoInc) and (AField.FieldKind <> fkLookup);
end;

function TyFieldCanAcceptKey(AField: TField; AKey: Char): Boolean;
begin
  Result := TyFieldIsEditable(AField) and AField.IsValidChar(AKey);
end;

function TyDBLoadedText(const AText: string): TTyDBLoadedValue;
begin
  Result := Default(TTyDBLoadedValue);
  Result.Kind := lvText;
  Result.Text := AText;
end;

function TyDBLoadedNumber(AValue: Double; AIsNull: Boolean): TTyDBLoadedValue;
begin
  Result := Default(TTyDBLoadedValue);
  Result.Kind := lvNumber;
  Result.Number := AValue;
  Result.IsNull := AIsNull;
end;

function TyDBLoadedIndex(AIndex: Integer): TTyDBLoadedValue;
begin
  Result := Default(TTyDBLoadedValue);
  Result.Kind := lvIndex;
  Result.Index := AIndex;
end;

function TyDBLoadedDate(AValue: TDateTime; AIsNull: Boolean): TTyDBLoadedValue;
begin
  Result := Default(TTyDBLoadedValue);
  Result.Kind := lvDate;
  Result.IsNull := AIsNull;
  if not AIsNull then Result.Date := AValue;
end;

function IsNoted(AField: TField): Boolean;
begin
  Result := (AField.FieldKind = fkData) and not AField.IsBlob;
end;

function RecordValues(ADataSet: TDataSet): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to ADataSet.FieldCount - 1 do
    if IsNoted(ADataSet.Fields[i]) then
    begin
      { a TJSONDataSet raises for a date it cannot read, also in a field that nothing shows }
      try
        Result := Result + ADataSet.Fields[i].AsString;
      except
        on E: EConvertError do ;
      end;
      Result := Result + #0;
    end;
end;

function TyDBHasData(ALink: TDataLink): Boolean;
begin
  Result := ALink.Active and (ALink.DataSet <> nil) and ALink.DataSet.Active;
end;

procedure TyDBFillWindow(ALink: TDataLink);
var
  link: TDataLinkAccess;
  first, rows, last: Integer;
begin
  if not TyDBHasData(ALink) then Exit;
  link := TDataLinkAccess(ALink);
  first := link.FirstRecord;
  rows := link.BufferCount;
  { Over all that the dataset holds RecordCount is the number of records in that. }
  link.BufferCount := TDataSetAccess(link.DataSet).BufferCount;
  last := link.RecordCount - rows;
  link.BufferCount := rows;
  if first > last then first := last;
  if first < 0 then first := 0;
  link.FirstRecord := first;
end;

function TyDBSameBookmark(ADataSet: TDataSet; const A, B: TBookmark; AAsk: Boolean): Boolean;
begin
  if (Length(A) = Length(B)) and ((A = nil) or CompareMem(@A[0], @B[0], Length(A))) then
    Exit(True);
  Result := AAsk and not (ADataSet is TCustomBufDataset) and (ADataSet.CompareBookmarks(A, B) = 0)
    { TDataSet's own answer is 0, to any two (#781). }
    and (ADataSet.CompareBookmarks(A, nil) <> 0);
end;

function TyDBTellsValid(ADataSet: TDataSet): Boolean;
var
  here: TBookmark;
begin
  here := ADataSet.GetBookmark;
  Result := ADataSet.IsEmpty or ((here <> nil) and ADataSet.BookmarkValid(here));
end;

function TyDBGoTo(ADataSet: TDataSet; const ABookmark: TBookmark): Boolean;
begin
  if ABookmark = nil then Exit(False);
  try
    { as TDataSet.GotoBookmark does }
    TDataSetAccess(ADataSet).InternalGotoBookmark(Pointer(ABookmark));
    ADataSet.Resync([rmExact, rmCenter]);
  except
    { not always an EDatabaseError: EParadox is none }
    on E: Exception do
      if (E is EAbort) or (E is EExternal) then raise else Exit(False);
  end;
  Result := TyDBSameBookmark(ADataSet, ADataSet.GetBookmark, ABookmark, True);
end;

function TyDBGoneRecords(ADataSet: TDataSet; const AMarks: array of TTyDBRecordMark):
  TBooleanDynArray;
var
  tells: Boolean;
  i, left, order: Integer;
  here: TBookmark;
  missing: TDynHashArray;

  { A bookmark of a TBufDataset is a pointer to the record. }
  function RecordOf(const ABookmark: TBookmark): PBufRecLinkItem;
  begin
    Result := PBufBookmark(@ABookmark[0])^.BookmarkData;
  end;

  procedure Look(ARecord: PBufRecLinkItem; AForward: Boolean);
  begin
    while (ARecord <> nil) and (left > 0) and (missing.Count > 0) do
    begin
      if missing.Contains(ARecord) then missing.Remove(ARecord);
      Dec(left);
      if AForward then ARecord := ARecord[order].next else ARecord := ARecord[order].prior;
    end;
  end;

begin
  Result := nil;
  SetLength(Result, Length(AMarks));
  tells := False;
  for i := 0 to High(AMarks) do
  begin
    Result[i] := not ADataSet.BookmarkValid(AMarks[i].Place);
    if not Result[i] then tells := True;
  end;
  if not tells and not TyDBTellsValid(ADataSet) then
  begin
    here := ADataSet.GetBookmark;
    ADataSet.DisableControls;
    try
      for i := 0 to High(AMarks) do
        Result[i] := (ADataSet.State = dsBrowse) and not TyDBGoTo(ADataSet, AMarks[i].Place);
      if ADataSet.State = dsBrowse then TyDBGoTo(ADataSet, here);
    finally
      ADataSet.EnableControls;
    end;
    Exit;
  end;
  if not (ADataSet is TCustomBufDataset) or not (ADataSet.State in [dsBrowse, dsEdit]) then Exit;
  missing := TDynHashArray.Create;
  try
    for i := 0 to High(AMarks) do
      if not Result[i] then missing.Add(RecordOf(AMarks[i].Place));
    { The current record is there, and the others are linked to it in both directions. After the last
      one comes a spare, which is not to be looked at: RecordCount tells when that is.
      There are links for each index, and CancelUpdates puts a deleted record back into the one in use
      only. If that is not found, renamed meanwhile, no record is: a mark less, but none that leads
      to a freed record. }
    here := ADataSet.GetBookmark;
    with TCustomBufDataset(ADataSet) do order := IndexDefs.IndexOf(IndexName);
    if (here <> nil) and (order >= 0) then
    begin
      left := ADataSet.RecordCount;
      Look(RecordOf(here), False);
      Look(RecordOf(here)[order].next, True);
    end;
    for i := 0 to High(AMarks) do
      if not Result[i] then Result[i] := missing.Contains(RecordOf(AMarks[i].Place));
  finally
    missing.Free;
  end;
end;

{ Is there a value in ANow wherever there is one in ANoted? It may be another one. }
function NoneIsGone(const ANow, ANoted: string): Boolean;
var
  now, noted: TStringArray;
  i: Integer;
begin
  now := ANow.Split([#0]);
  noted := ANoted.Split([#0]);
  Result := Length(now) = Length(noted);
  for i := 0 to High(noted) do
    Result := Result and ((noted[i] = '') or (now[i] <> ''));
end;

function TyDBHasFirstValueOf(ADataSet: TDataSet; const AMark: TTyDBRecordMark; AExcept: TField):
  Boolean;
var
  noted: TStringArray;
  f: TField;
  i, n: Integer;
begin
  noted := AMark.Values.Split([#0]);
  n := 0;
  for i := 0 to ADataSet.FieldCount - 1 do
  begin
    f := ADataSet.Fields[i];
    if not IsNoted(f) then Continue;
    if n > High(noted) then Break;
    if (f <> AExcept) and (noted[n] <> '') then Exit(f.AsString = noted[n]);
    Inc(n);
  end;
  Result := False;
end;

function TyDBMarkRecord(ADataSet: TDataSet; AOnlyPlace: Boolean): TTyDBRecordMark;
begin
  Result := Default(TTyDBRecordMark);
  Result.IsNew := ADataSet.State = dsInsert;
  Result.Place := ADataSet.GetBookmark;
  Result.Count := -1;
  if AOnlyPlace then Exit;
  Result.Count := ADataSet.RecordCount;
  Result.Values := RecordValues(ADataSet);
end;

{ What the record held before the changes that are not applied yet; '' when there are none, or the
  dataset does not say. }
function AppliedValues(ADataSet: TDataSet): string;
var
  state: TDataSetState;
begin
  Result := '';
  if not (ADataSet is TCustomBufDataset) or (ADataSet.UpdateStatus <> usModified) then Exit;
  { as TField.OldValue does }
  state := TDataSetAccess(ADataSet).SetTempState(dsOldValue);
  try
    Result := RecordValues(ADataSet);
  finally
    TDataSetAccess(ADataSet).RestoreState(state);
  end;
end;

function TyDBNoteRecord(ADataSet: TDataSet): TTyDBRecordMark;
begin
  Result := TyDBMarkRecord(ADataSet);
  Result.Applied := AppliedValues(ADataSet);
end;

{ Are ANow the values of the record that held ANoted? Applying a change can fill an empty number, and
  what else the server is known to write. }
function SameValues(ADataSet: TDataSet; const ANow, ANoted: string): Boolean;
var
  now, noted: TStringArray;
  f: TField;
  i, n: Integer;
begin
  if ANow = ANoted then Exit(True);
  now := ANow.Split([#0]);
  noted := ANoted.Split([#0]);
  if (ANoted = '') or (Length(now) <> Length(noted)) then Exit(False);
  n := 0;
  for i := 0 to ADataSet.FieldCount - 1 do
  begin
    f := ADataSet.Fields[i];
    if not IsNoted(f) then Continue;
    if (now[n] <> noted[n]) and not (pfRefreshOnUpdate in f.ProviderFlags)
      and ((noted[n] <> '') or not ((f.DataType = ftAutoInc)
        or (pfRefreshOnInsert in f.ProviderFlags))) then Exit(False);
    Inc(n);
  end;
  Result := True;
end;

function TyDBIsSameRecord(ADataSet: TDataSet; const AMark: TTyDBRecordMark): Boolean;
var
  values: string;
begin
  values := RecordValues(ADataSet);
  Result := SameValues(ADataSet, values, AMark.Values) or SameValues(ADataSet, values, AMark.Applied);
  if Result then Exit;
  values := AppliedValues(ADataSet);
  Result := (values <> '') and (SameValues(ADataSet, values, AMark.Values)
    or SameValues(ADataSet, values, AMark.Applied));
end;

function TyDBHasRecord(ADataSet: TDataSet; const AMark: TTyDBRecordMark): Boolean;
var
  here: TBookmark;
begin
  here := ADataSet.GetBookmark;
  Result := not TyDBGoneRecords(ADataSet, AMark)[0] and TyDBGoTo(ADataSet, AMark.Place)
    and TyDBIsSameRecord(ADataSet, AMark);
  TyDBGoTo(ADataSet, here);
end;

function TyDBDeletionWaits(ADataSet: TDataSet; const AMark: TTyDBRecordMark): Boolean;
var
  data: TBufDatasetAccess;
  here: TBufBookmark;
begin
  { UpdateStatus is that of the record in the active buffer, which it finds by its bookmark. It does
    not look into the record. }
  data := TBufDatasetAccess(ADataSet);
  data.GetBookmarkData(data.ActiveBuffer, @here);
  data.SetBookmarkData(data.ActiveBuffer, @AMark.Place[0]);
  try
    Result := data.UpdateStatus = usDeleted;
  finally
    data.SetBookmarkData(data.ActiveBuffer, @here);
  end;
end;

function TyDBIsMarkedRecord(ADataSet: TDataSet; const AMark: TTyDBRecordMark;
  ASure: Boolean): Boolean;
var
  values: string;
begin
  Result := False;
  if AMark.IsNew and (ADataSet.State = dsEdit) then
    Exit((Trim(AMark.Values) <> '') and (ADataSet.RecordCount = AMark.Count + 1)
      and (RecordValues(ADataSet) = AMark.Values));
  if AMark.IsNew <> (ADataSet.State = dsInsert) then Exit;
  { Another new record has other values, from OnNewRecord, and nobody has written any. }
  if ASure and AMark.IsNew then
    Exit(ADataSet.Modified or (RecordValues(ADataSet) = AMark.Values));
  if ASure and (AMark.Place = nil) then Exit(True);
  if not AMark.IsNew and (AMark.Place = nil) then Exit;
  if not TyDBSameBookmark(ADataSet, ADataSet.GetBookmark, AMark.Place, ASure) then Exit;
  if ASure or (AMark.Count < 0) then Exit(True);
  values := RecordValues(ADataSet);
  if not AMark.IsNew then
    Result := (ADataSet.RecordCount >= AMark.Count) or (values = AMark.Values)
  else
    Result := (ADataSet.RecordCount >= AMark.Count) and ((values = AMark.Values)
      or (ADataSet.Modified
        and ((ADataSet.RecordCount = AMark.Count) or NoneIsGone(values, AMark.Values))));
end;

{ Is ADataSet on a new record that goes to the end? EOF does not tell: it stays True when one is
  inserted before the last. }
function IsAppended(ADataSet: TDataSet): Boolean;
begin
  Result := (ADataSet.State = dsInsert)
    and (TDataSetAccess(ADataSet).GetBookmarkFlag(ADataSet.ActiveBuffer) = bfEOF);
end;

function TyDBNoteGoal(ALink: TDataLink; ARows: Integer): TTyDBGoal;
var
  here: Integer;
begin
  Result := Default(TTyDBGoal);
  Result.Rows := ARows;
  if (ARows = 0) or (ALink = nil) or not TyDBHasData(ALink)
    or not (ALink.DataSet.State in [dsEdit, dsInsert]) then Exit;
  here := ALink.ActiveRecord;
  { After a Cancel the dataset is on the record below the new one, or on the last one when that was
    appended. }
  if (ALink.DataSet.State = dsInsert) and ((ARows < 0) = IsAppended(ALink.DataSet)) then
    Result.Less := Sign(ARows);
  if (here + ARows < 0) or (here + ARows >= ALink.RecordCount) then Exit;
  ALink.ActiveRecord := here + ARows;
  try
    Result.Mark := TyDBMarkRecord(ALink.DataSet, True);
  finally
    ALink.ActiveRecord := here;
  end;
end;

function TyDBIsAtGoal(ALink: TDataLink; const AGoal: TTyDBGoal): Boolean;
begin
  Result := (AGoal.Mark.Place <> nil) and TyDBHasData(ALink)
    and TyDBSameBookmark(ALink.DataSet, ALink.DataSet.GetBookmark, AGoal.Mark.Place, True);
end;

function TyDBReachGoal(ALink: TDataLink; const AGoal: TTyDBGoal): Boolean;
var
  ds: TDataSet;
  rows, here, i: Integer;
  untold: Boolean;
begin
  Result := False;
  ds := ALink.DataSet;
  rows := AGoal.Rows - AGoal.Less;
  { The record is left, or was since, and Cancel and Post tell of no scroll. }
  untold := (ds.State in [dsEdit, dsInsert]) or ((AGoal.Rows <> 0) and (AGoal.Mark.Place <> nil));
  if ds.State in [dsEdit, dsInsert] then
  begin
    ds.UpdateRecord;       { as CheckBrowseMode does: another control may have a text for it }
    if ds.Modified then
    begin
      rows := AGoal.Rows;
      ds.Post;
    end
    else
      ds.Cancel;
    { A handler has closed it, or begun a new record. One that edits again is left all the same. }
    if not TyDBHasData(ALink) or (ds.State = dsInsert) then Exit;
  end;
  if AGoal.Mark.Place <> nil then
  begin
    { Which row has it now? }
    here := ALink.ActiveRecord;
    i := ALink.RecordCount;
    try
      repeat
        Dec(i);
        if i >= 0 then ALink.ActiveRecord := i;
      until (i < 0) or TyDBIsAtGoal(ALink, AGoal);
    finally
      ALink.ActiveRecord := here;
    end;
    rows := i - here;
    if i < 0 then
    begin
      Result := not TyDBGoneRecords(ds, AGoal.Mark)[0];
      if Result then
      begin
        { as GotoBookmark does, but that goes on when BeforeScroll has closed it }
        ds.CheckBrowseMode;
        TDataSetAccess(ds).DoBeforeScroll;
        Result := TyDBHasData(ALink) and TyDBGoTo(ds, AGoal.Mark.Place);
      end;
      if untold and TyDBHasData(ALink) then TDataSetAccess(ds).DoAfterScroll;
      Exit;
    end;
  end;
  if rows <> 0 then Result := TDataLinkAccess(ALink).MoveBy(rows) <> 0
  else if untold then TDataSetAccess(ds).DoAfterScroll;
end;

function TyDBRecordNumber(ALink: TDataLink): Integer;
var
  ds: TDataSetAccess;
  state: TDataSetState;
  here: Integer;
begin
  ds := TDataSetAccess(ALink.DataSet);
  if IsAppended(ds) then Exit(ds.RecordCount + 1);
  Result := ds.RecNo;
  if (Result > 0) or (ds.State <> dsInsert) then Exit;
  { There is one below. TDataSet.DoInsert moves the records from there on by a buffer: when the new one
    is in the last, that is in the spare one after it. Many datasets say 0 to all while there is a new
    record, so it is asked as if there were none; nobody hears of that, as with TField.OldValue. }
  here := ALink.ActiveRecord;
  state := ds.SetTempState(dsBrowse);
  try
    ALink.ActiveRecord := here + 1;
    Result := ds.RecNo;
  finally
    ALink.ActiveRecord := here;
    ds.RestoreState(state);
  end;
end;

{ TTyDBFieldLink }

{ Some datasets free the fields they made when they close, and all of them when they are freed. With
  the controls disabled the link is not told, and LCL's goes on with the field it had. One without
  an open dataset is about to be told, and leaves its field alone till then: the dataset may be in
  its destructor. }
function TTyDBFieldLink.FieldIsGone: Boolean;
begin
  Result := (Field <> nil) and (not TyDBHasData(Self) or (DataSet.Fields.IndexOf(Field) < 0)
    or not SameText(Field.FieldName, FieldName));
end;

{ '' for a blob, which may be large: that is not compared. }
function TTyDBFieldLink.FieldValue: string;
begin
  if (Field = nil) or Field.IsBlob then Result := '' else Result := Field.AsString;
end;

procedure TTyDBFieldLink.MarkShown;
begin
  FChanging := False;
  if not Editing then Exit;
  FMark := TyDBMarkRecord(DataSet, True);
  FMarkValue := FieldValue;
end;

procedure TTyDBFieldLink.EditingChanged;
begin
  if FieldIsGone and TyDBHasData(Self) then
    LayoutChanged   { finds the new one, and comes here again }
  else
  begin
    inherited EditingChanged;
    MarkShown;
  end;
end;

procedure TTyDBFieldLink.RecordChanged(AField: TField);
begin
  inherited RecordChanged(AField);
  if (AField = nil) or (AField = Field) then
    MarkShown
  else if (Field <> nil) and (Field.FieldKind = fkLookup) then
    FMarkValue := FieldValue;   { with its key }
end;

procedure TTyDBFieldLink.Reset;
begin
  if not FieldIsGone then
  begin
    inherited Reset;
    MarkShown;
  end
  else if TyDBHasData(Self) then
    LayoutChanged;
end;

{ Asked also while the dataset tells of its moves: the links hear of one after the other. When the
  controls are enabled again, OnStateChange, or a handler of a control that has been told, may take
  the focus from this one, whose link still has the record from before. }
function TTyDBFieldLink.IsOnItsRecord: Boolean;
begin
  Result := (DataSet <> nil) and not FieldIsGone and (DataSet.State in dsEditModes)
    and TyDBIsMarkedRecord(DataSet, FMark, not DataSet.ControlsDisabled)
    { As in TyDBIsMarkedRecord; code may have written the field meanwhile. }
    and (not DataSet.ControlsDisabled or DataSet.Modified or (FieldValue = FMarkValue));
end;

function TTyDBFieldLink.BeginChange: Boolean;
begin
  Result := (DataSet <> nil) and (not DataSet.ControlsDisabled or FChanging or IsOnItsRecord
      { A new record that a program has posted and edits again, all with the controls disabled,
        has a bookmark now that tells nothing. The control shows what the field holds. }
      or (FMark.IsNew and (DataSet.State = dsEdit) and not FieldIsGone
        and (FieldValue = FMarkValue)))
    and Edit;
  if not Result or FChanging then Exit;
  FMark := TyDBMarkRecord(DataSet);
  FChanging := True;
end;

procedure TTyDBFieldLink.UpdateData;
var
  writer: TNotifyEvent;
  lost: Boolean;
begin
  lost := FChanging and not IsOnItsRecord;
  writer := OnUpdateData;
  if lost then OnUpdateData := nil;   { nowhere: LCL's forgets the change }
  try
    inherited UpdateData;             { refused, it raises: the user goes on with the same change }
  finally
    OnUpdateData := writer;
  end;
  if lost then
    Reset                             { the record there is }
  else if FChanging then
    MarkShown;
end;

{ ALink.Edit with the control's DataChange held off (see TyDBUserChanged). }
function StartEdit(ALink: TFieldDataLink; var AInUserEdit: Boolean): Boolean;
begin
  AInUserEdit := True;
  try
    if ALink is TTyDBFieldLink then
      Result := TTyDBFieldLink(ALink).BeginChange
    else
      Result := ALink.Edit;
  finally
    AInUserEdit := False;
  end;
end;

procedure ResetLink(ALink: TFieldDataLink);
begin
  if ALink is TTyDBFieldLink then TTyDBFieldLink(ALink).Reset else ALink.Reset;
end;

procedure TyDBUserChanged(ALink: TFieldDataLink; var AInUserEdit: Boolean);
begin
  if (ALink.Field <> nil) and (ALink.Field.FieldKind <> fkLookup)
    and not TyFieldIsEditable(ALink.Field) then
    ResetLink(ALink)
  else if StartEdit(ALink, AInUserEdit) then
    ALink.Modified
  else
    ResetLink(ALink);
end;

function TyDBEditAllowed(ALink: TFieldDataLink; var AInUserEdit: Boolean): Boolean;
begin
  Result := TyFieldIsEditable(ALink.Field) and StartEdit(ALink, AInUserEdit);
end;

function TyDBEditCanBegin(ALink: TFieldDataLink): Boolean;
begin
  Result := ALink.CanModify and (ALink.DataSource <> nil)
    and (ALink.DataSource.AutoEdit or (ALink.DataSource.State in dsEditModes));
end;

function TyDBKeyAllowed(ALink: TFieldDataLink; const AKey: string;
  var AInUserEdit: Boolean): Boolean;
var
  ch: Char;
begin
  if Length(AKey) = 1 then ch := AKey[1] else ch := #255;
  Result := TyFieldCanAcceptKey(ALink.Field, ch) and StartEdit(ALink, AInUserEdit);
end;

procedure TyDBChoiceChanged(ALink: TFieldDataLink; var AInUserEdit: Boolean);
begin
  TyDBUserChanged(ALink, AInUserEdit);
  if ALink.Editing then
    ALink.UpdateRecord;
end;

function TyDBWordListHas(const AWords, AText: string): Boolean;
var
  rest, w: string;
  p: Integer;
begin
  Result := False;
  rest := AWords;
  while rest <> '' do
  begin
    p := Pos(';', rest);
    if p = 0 then p := Length(rest) + 1;
    w := Trim(Copy(rest, 1, p - 1));
    Delete(rest, 1, p);
    if (w <> '') and (UTF8CompareText(w, Trim(AText)) = 0) then Exit(True);
  end;
end;

function TyDBFirstWord(const AWords: string): string;
var
  p: Integer;
begin
  p := Pos(';', AWords);
  if p = 0 then p := Length(AWords) + 1;
  Result := Trim(Copy(AWords, 1, p - 1));
end;

function IsIntegerField(AField: TField): Boolean;
begin
  Result := AField.DataType in [ftSmallint, ftInteger, ftWord, ftAutoInc, ftLargeint];
end;

function IsCurrencyField(AField: TField): Boolean;
begin
  Result := AField.DataType in [ftCurrency, ftBCD, ftFMTBcd];
end;

function TyDBReadNumber(AField: TField): Double;
begin
  if IsIntegerField(AField) then
    Result := AField.AsLargeInt
  else if IsCurrencyField(AField) then
    Result := AField.AsCurrency
  else
    Result := AField.AsFloat;
end;

function TyDBStoredNumber(AField: TField; AValue: Double): Double;
begin
  if not IsIntegerField(AField) then Exit(AValue);
  if AValue < 0 then
    Result := -Int(-AValue + 0.5)
  else
    Result := Int(AValue + 0.5);
end;

procedure TyDBWriteNumber(AField: TField; AValue: Double);
begin
  if IsIntegerField(AField) then
    AField.AsLargeInt := Round(AValue)
  else if IsCurrencyField(AField) then
    AField.AsCurrency := AValue
  else
    AField.AsFloat := AValue;
end;

end.
