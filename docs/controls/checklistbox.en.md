# TTyCheckListBox

[中文](checklistbox.md)

`TTyCheckListBox` in `tyControls.CheckListBox` adds three-state checkboxes, group headers and per-row enablement to [TTyCustomListBox](listbox.md). Click a checkbox or press Space on the selected row to toggle it.

## Set the initial state in Lazarus

Edit the captions in `Items` first. Right-click the target row in the form designer and open **Row state**. The menu shows the zero-based index and caption so you can distinguish duplicate captions.

Choose **Unchecked**, **Checked**, **Partially checked** or **Header**. Clear **Enabled** to prevent the user from toggling the row. To turn a header back into an ordinary row, right-click it and choose a check state.

The form saves these settings by row in `ItemStates`. A list with default rows needs no extra data. Older forms load with enabled, unchecked rows. Editing the text in the Object Inspector's `Items` editor afterwards keeps each remaining row's state. Rows are matched by text first (rows with the same text pair off in order) and by position only when the text is new, so inserting or deleting a row does not shift the states of the rows below it, and a row renamed in place keeps its state. Added rows start plain. At run time, assigning a list of strings to `Items` creates new rows with no states, as LCL's `TCheckListBox` does. Assigning another check list's `Items`, at design time or run time, brings that list's states, including default rows and header rows. Changes made while the application runs do not update the form file.

## Set row properties in code

```pascal
uses StdCtrls, tyControls.CheckListBox;

procedure TMainForm.InitChoices;
begin
  Choices.Items.BeginUpdate;
  try
    Choices.Items.Clear;
    Choices.Items.Add('Reports');
    Choices.Items.Add('Sales');
    Choices.Items.Add('Inventory');
    Choices.Header[0] := True;
    Choices.Checked[1] := True;
    Choices.State[2] := cbGrayed;
    Choices.ItemEnabled[2] := False;
  finally
    Choices.Items.EndUpdate;
  end;
end;
```

| Member | Behavior |
|---|---|
| `State[I]` | Reads or writes `cbUnchecked`, `cbChecked` or `cbGrayed`. |
| `Checked[I]` | Reads both checked and grayed as true. Assigning a Boolean sets checked or unchecked. |
| `AllowGrayed` | Adds the grayed state to the user toggle cycle. Defaults to false. |
| `Header[I]` | Makes a caption row. Headers have no checkbox and cannot be selected. |
| `ItemEnabled[I]` | Prevents a click or Space from toggling a disabled row. The existing check state remains. |
| `OnClickCheck` | Fires when the user toggles a checkbox. Loading a form or setting a state in code is silent. |

Check states and enablement use `Items.Objects[I]`. Keep application data separately. The header flag travels with the row through sorting and deletion. The form never stores application pointers.
