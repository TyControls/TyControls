{ tyControls.Form, part of the unit's implementation (an include file, not a unit of its own):
  TTyFormImageListWarnings and the hook that queues a TTyForm's design-time image-list messages.
  Included by tyControls.Form.pas; the class declaration and its globals stay there. }

constructor TTyFormImageListWarnings.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FTexts := TStringList.Create;
end;

destructor TTyFormImageListWarnings.Destroy;
begin
  if Application <> nil then Application.RemoveAsyncCalls(Self);
  FTexts.Free;
  inherited Destroy;
end;

procedure TTyFormImageListWarnings.Add(AForm: TTyForm; const AText: string);
begin
  if FTexts.IndexOfObject(AForm) < 0 then AForm.FreeNotification(Self);
  FTexts.AddObject(AText, AForm);
  if not FQueued and (Application <> nil) then
  begin
    FQueued := True;
    Application.QueueAsyncCall(@Flush, 0);
  end;
end;

procedure TTyFormImageListWarnings.Notification(AComponent: TComponent; Operation: TOperation);
var
  i: Integer;
begin
  inherited Notification(AComponent, Operation);
  if Operation <> opRemove then Exit;
  for i := FTexts.Count - 1 downto 0 do
    if FTexts.Objects[i] = AComponent then FTexts.Delete(i);
end;

procedure TTyFormImageListWarnings.Flush(Data: PtrInt);
var
  f: TTyForm;
  text: string;
begin
  FQueued := False;
  { Each text is taken off BEFORE its message is shown: the message is modal, and a form read
    meanwhile queues texts of its own. }
  while FTexts.Count > 0 do
  begin
    f := TTyForm(FTexts.Objects[0]);
    text := FTexts[0];
    FTexts.Delete(0);
    if FTexts.IndexOfObject(f) < 0 then f.RemoveFreeNotification(Self);
    f.ShowDesignWarning(text);
  end;
end;

procedure FormImageListWarning(ARoot: TComponent; const AText: string);
begin
  if (ARoot is TTyForm) and (csDesigning in ARoot.ComponentState) then
  begin
    if GFormImageListWarnings = nil then
      GFormImageListWarnings := TTyFormImageListWarnings.Create(nil);
    GFormImageListWarnings.Add(TTyForm(ARoot), AText);
  end
  else if Assigned(GPrevImageListHook) then
    GPrevImageListHook(ARoot, AText);
end;

procedure TyFlushImageListWarnings;
begin
  if GFormImageListWarnings <> nil then GFormImageListWarnings.Flush(0);
end;
