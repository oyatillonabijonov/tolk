package uz.silex.tolk;

import android.content.Context;
import android.content.res.Configuration;
import android.graphics.Color;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.StateListDrawable;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.view.Gravity;
import android.view.HapticFeedbackConstants;
import android.view.MotionEvent;
import android.view.WindowInsets;
import android.widget.LinearLayout;
import android.widget.TextView;

final class KeyboardSurface extends LinearLayout {
    interface Listener {
        void type(String text);
        void delete();
        void enter();
        void mode(boolean russian);
        void nextKeyboard();
    }

    private final Listener listener;
    private final Phonetics rules;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private final boolean dark;
    private boolean russian = true;
    private boolean symbols;
    private boolean haptics;
    private int shift;
    private long previousShift;
    private boolean didRepeat;

    private final Runnable repeat = new Runnable() {
        @Override public void run() {
            didRepeat = true;
            listener.delete();
            handler.postDelayed(this, 75);
        }
    };

    KeyboardSurface(Context context, Phonetics rules, Listener listener) {
        super(context);
        this.rules = rules;
        this.listener = listener;
        dark = (getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK)
                == Configuration.UI_MODE_NIGHT_YES;
        haptics = context.getSharedPreferences("tolk", Context.MODE_PRIVATE).getBoolean("haptics", true);
        setOrientation(VERTICAL);
        setPadding(dp(5), dp(4), dp(5), dp(5));
        setBackgroundColor(color("#EFEDF5", "#15151E"));
        setOnApplyWindowInsetsListener((view, insets) -> {
            int navigationBottom = Build.VERSION.SDK_INT >= 30
                    ? insets.getInsets(WindowInsets.Type.navigationBars()).bottom : 0;
            setPadding(dp(5), dp(4), dp(5), Math.max(dp(5), navigationBottom));
            return insets;
        });
        rebuild();
    }

    void start(boolean transliterate, boolean startWithSymbols) {
        russian = transliterate;
        symbols = startWithSymbols;
        shift = 0;
        rebuild();
    }

    private void rebuild() {
        removeAllViews();
        LinearLayout toolbar = row(34);
        TextView label = caption(russian ? "Lotin → Кирилл" : "Lotin", 14, true);
        label.setGravity(Gravity.CENTER_VERTICAL);
        label.setPadding(dp(8), 0, 0, 0);
        toolbar.addView(label, new LayoutParams(0, LayoutParams.MATCH_PARENT, 1));
        KeyView vibration = add(toolbar, haptics ? "Haptika ✓" : "Haptika", null, "Haptika", 0, 76, true, true, () -> {
            haptics = !haptics;
            getContext().getSharedPreferences("tolk", Context.MODE_PRIVATE).edit().putBoolean("haptics", haptics).apply();
            if (haptics) performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP);
            rebuild();
        });
        vibration.setSelected(haptics);

        String[] lines = symbols ? new String[]{"1234567890", "@#%&-+()/", "!?.,:;\"'"}
                : new String[]{"qwertyuiop", "asdfghjkl", "zxcvbnm'"};
        for (int index = 0; index < lines.length; index++) {
            LinearLayout row = row(44);
            if (index == 2 && !symbols) {
                add(row, shift == 2 ? "⇪" : "⇧", null, "Shift", 1.15f, 0, true, shift > 0, () -> {
                    long now = SystemClock.uptimeMillis();
                    shift = shift == 1 && now - previousShift <= 340 ? 2 : shift == 0 ? 1 : 0;
                    previousShift = now;
                    rebuild();
                });
            }
            for (char letter : lines[index].toCharArray()) {
                String value = String.valueOf(shift > 0 && !symbols ? Character.toUpperCase(letter) : letter);
                String hint = russian && !symbols ? rules.convert(value, false) : null;
                add(row, value, hint, hint == null ? value : value + ", " + hint, 1, 0, false, false, () -> {
                    listener.type(value);
                    if (shift == 1 && !symbols) {
                        shift = 0;
                        rebuild();
                    }
                });
            }
            if (index == 2) {
                KeyView backspace = add(row, "⌫", null, "O‘chirish", 1.15f, 0, true, false, () -> {
                    if (!didRepeat) listener.delete();
                    didRepeat = false;
                });
                backspace.repeats = true;
            }
        }

        LinearLayout bottom = row(44);
        add(bottom, symbols ? "ABC" : "123", null, "Harf va raqamlar", 0, 45, true, false, () -> {
            symbols = !symbols;
            rebuild();
        });
        add(bottom, russian ? "РУ" : "LAT", null, "Tilni almashtirish", 0, 46, true, true, () -> {
            russian = !russian;
            shift = 0;
            symbols = false;
            listener.mode(russian);
            rebuild();
        });
        add(bottom, "◎", null, "Keyingi klaviatura", 0, 39, true, false, listener::nextKeyboard);
        add(bottom, russian ? "Пробел" : "Probel", null, "Probel", 1, 0, true, false, () -> listener.type(" "));
        add(bottom, "↵", null, "Enter", 0, 47, true, false, listener::enter);
    }

    void stopRepeating() {
        handler.removeCallbacks(repeat);
    }

    @Override protected void onDetachedFromWindow() {
        stopRepeating();
        super.onDetachedFromWindow();
    }

    private LinearLayout row(int height) {
        LinearLayout result = new LinearLayout(getContext());
        LayoutParams params = new LayoutParams(LayoutParams.MATCH_PARENT, dp(height));
        params.bottomMargin = dp(4);
        addView(result, params);
        return result;
    }

    private KeyView add(LinearLayout row, String label, String hint, String description, float weight,
                        int width, boolean accessory, boolean accent, Runnable action) {
        KeyView view = new KeyView(getContext());
        view.setGravity(Gravity.CENTER);
        view.setOrientation(VERTICAL);
        TextView main = caption(label, label.length() == 1 ? 19 : 12, false);
        view.addView(main);
        if (hint != null) view.addView(caption(hint, 10, true));
        view.setContentDescription(description);
        view.setFocusable(true);
        view.setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_YES);
        view.setOnClickListener(v -> action.run());
        view.setSoundEffectsEnabled(false);

        int fill = accent ? color("#DECEF9", "#473660")
                : accessory ? color("#E0DDEA", "#272733") : color("#FAF9FC", "#333341");
        StateListDrawable states = new StateListDrawable();
        states.addState(new int[]{android.R.attr.state_pressed}, rounded(color("#B8A6E0", "#665087")));
        states.addState(new int[]{android.R.attr.state_focused}, rounded(color("#D8C6FA", "#544373")));
        states.addState(new int[0], rounded(fill));
        view.setBackground(states);
        LayoutParams params = new LayoutParams(dp(width), LayoutParams.MATCH_PARENT, weight);
        params.setMargins(dp(2), 0, dp(2), 0);
        row.addView(view, params);
        return view;
    }

    private TextView caption(String text, int size, boolean subdued) {
        TextView view = new TextView(getContext());
        view.setText(text);
        view.setTextSize(size);
        view.setGravity(Gravity.CENTER);
        view.setIncludeFontPadding(false);
        view.setTextColor(subdued ? color("#584E6D", "#C7BCD9") : color("#211C2D", "#F9F6FF"));
        view.setImportantForAccessibility(IMPORTANT_FOR_ACCESSIBILITY_NO);
        return view;
    }

    private GradientDrawable rounded(int fill) {
        GradientDrawable shape = new GradientDrawable();
        shape.setCornerRadius(dp(9));
        shape.setColor(fill);
        return shape;
    }

    private int color(String light, String dim) { return Color.parseColor(dark ? dim : light); }
    private int dp(float value) { return Math.round(getResources().getDisplayMetrics().density * value); }

    private final class KeyView extends LinearLayout {
        boolean repeats;
        KeyView(Context context) { super(context); }

        @Override public boolean onTouchEvent(MotionEvent event) {
            switch (event.getActionMasked()) {
                case MotionEvent.ACTION_DOWN:
                    if (haptics) performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP);
                    if (repeats) {
                        didRepeat = false;
                        stopRepeating();
                        handler.postDelayed(repeat, 380);
                    }
                    break;
                case MotionEvent.ACTION_MOVE:
                    if (event.getX() < 0 || event.getX() >= getWidth()
                            || event.getY() < 0 || event.getY() >= getHeight()) stopRepeating();
                    break;
                case MotionEvent.ACTION_UP:
                case MotionEvent.ACTION_CANCEL:
                    stopRepeating();
                    break;
                default: break;
            }
            return super.onTouchEvent(event);
        }
    }
}
