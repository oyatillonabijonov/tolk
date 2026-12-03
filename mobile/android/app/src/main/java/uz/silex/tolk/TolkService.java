package uz.silex.tolk;

import android.inputmethodservice.InputMethodService;
import android.text.InputType;
import android.view.View;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputConnection;

public final class TolkService extends InputMethodService implements KeyboardSurface.Listener {
    private final StringBuilder latin = new StringBuilder();
    private Phonetics rules;
    private KeyboardSurface keyboard;
    private boolean russian = true;

    @Override public void onCreate() {
        super.onCreate();
        rules = Phonetics.load(this);
    }

    @Override public View onCreateInputView() {
        keyboard = new KeyboardSurface(this, rules, this);
        return keyboard;
    }

    @Override public void onStartInputView(EditorInfo editor, boolean restarting) {
        super.onStartInputView(editor, restarting);
        latin.setLength(0);
        int kind = editor.inputType & InputType.TYPE_MASK_CLASS;
        keyboard.start(russian, kind == InputType.TYPE_CLASS_NUMBER || kind == InputType.TYPE_CLASS_PHONE);
    }

    @Override public void onFinishInputView(boolean finishingInput) {
        InputConnection input = getCurrentInputConnection();
        if (input != null) commit(input);
        if (keyboard != null) keyboard.stopRepeating();
        super.onFinishInputView(finishingInput);
    }

    @Override public void onUpdateSelection(int oldStart, int oldEnd, int newStart, int newEnd,
                                            int candidatesStart, int candidatesEnd) {
        super.onUpdateSelection(oldStart, oldEnd, newStart, newEnd, candidatesStart, candidatesEnd);
        if (latin.length() > 0 && candidatesEnd >= 0 && (newStart != candidatesEnd || newEnd != candidatesEnd)) {
            latin.setLength(0);
            InputConnection input = getCurrentInputConnection();
            if (input != null) input.finishComposingText();
        }
    }

    @Override public void type(String text) {
        InputConnection input = getCurrentInputConnection();
        if (input == null) return;
        char letter = text.charAt(0);
        if (russian && ((letter >= 'a' && letter <= 'z') || (letter >= 'A' && letter <= 'Z') || letter == '\'')) {
            latin.append(text);
            input.setComposingText(rules.convert(latin.toString(), false), 1);
        } else {
            commit(input);
            input.commitText(text, 1);
        }
    }

    @Override public void delete() {
        InputConnection input = getCurrentInputConnection();
        if (input == null) return;
        if (latin.length() > 0) {
            latin.deleteCharAt(latin.length() - 1);
            input.setComposingText(rules.convert(latin.toString(), false), 1);
            if (latin.length() == 0) input.finishComposingText();
            return;
        }
        CharSequence selected = input.getSelectedText(0);
        if (selected != null && selected.length() > 0) {
            input.commitText("", 1);
        } else if (!input.deleteSurroundingTextInCodePoints(1, 0)) {
            input.deleteSurroundingText(1, 0);
        }
    }

    @Override public void mode(boolean transliterate) {
        InputConnection input = getCurrentInputConnection();
        if (input != null) commit(input);
        russian = transliterate;
    }

    @Override public void enter() {
        InputConnection input = getCurrentInputConnection();
        if (input == null) return;
        commit(input);
        EditorInfo info = getCurrentInputEditorInfo();
        int action = info.imeOptions & EditorInfo.IME_MASK_ACTION;
        if ((info.imeOptions & EditorInfo.IME_FLAG_NO_ENTER_ACTION) == 0
                && action != EditorInfo.IME_ACTION_NONE && action != EditorInfo.IME_ACTION_UNSPECIFIED
                && input.performEditorAction(action)) return;
        input.commitText("\n", 1);
    }

    @Override public void nextKeyboard() {
        if (android.os.Build.VERSION.SDK_INT >= 28) {
            switchToNextInputMethod(false);
        } else {
            getSystemService(android.view.inputmethod.InputMethodManager.class).showInputMethodPicker();
        }
    }

    private void commit(InputConnection input) {
        if (latin.length() == 0) return;
        String corrected = rules.convert(latin.toString(), true);
        latin.setLength(0);
        input.commitText(corrected, 1);
    }
}
