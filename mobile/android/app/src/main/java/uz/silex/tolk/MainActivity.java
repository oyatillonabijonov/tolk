package uz.silex.tolk;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.provider.Settings;
import android.view.inputmethod.InputMethodManager;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;

public final class MainActivity extends Activity {
    @Override public void onCreate(Bundle savedState) {
        super.onCreate(savedState);
        LinearLayout panel = new LinearLayout(this);
        panel.setOrientation(LinearLayout.VERTICAL);
        panel.setPadding(dp(24), dp(28), dp(24), dp(24));
        panel.setFocusableInTouchMode(true);
        setContentView(panel);

        TextView title = new TextView(this);
        title.setText("Tolk");
        title.setTextSize(32);
        panel.addView(title);

        Button enable = new Button(this);
        enable.setText("1. Sozlamalarda Tolk’ni yoqing");
        enable.setOnClickListener(v -> startActivity(new Intent(Settings.ACTION_INPUT_METHOD_SETTINGS)));
        panel.addView(enable);

        Button pick = new Button(this);
        pick.setText("2. Klaviaturalardan Tolk’ni tanlang");
        pick.setOnClickListener(v -> getSystemService(InputMethodManager.class).showInputMethodPicker());
        panel.addView(pick);

        EditText field = new EditText(this);
        field.setHint("Shu yerda yozib ko‘ring");
        field.setMinLines(2);
        panel.addView(field);
    }

    private int dp(int value) { return Math.round(getResources().getDisplayMetrics().density * value); }
}
