package uz.silex.tolk;

import android.content.Context;
import org.json.JSONException;
import org.json.JSONObject;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.util.Locale;

final class Phonetics {
    private final JSONObject letters;
    private final JSONObject digraphs;
    private final JSONObject corrections;
    private final String consonants;

    private Phonetics(JSONObject rules) throws JSONException {
        letters = rules.getJSONObject("letters");
        digraphs = rules.getJSONObject("digraphs");
        corrections = rules.getJSONObject("corrections");
        consonants = rules.getString("consonants");
    }

    static Phonetics load(Context context) {
        try (InputStream input = context.getAssets().open("rules.json");
             ByteArrayOutputStream output = new ByteArrayOutputStream()) {
            byte[] buffer = new byte[1024];
            for (int count; (count = input.read(buffer)) != -1; ) {
                output.write(buffer, 0, count);
            }
            return new Phonetics(new JSONObject(output.toString("UTF-8")));
        } catch (IOException | JSONException error) {
            throw new IllegalStateException("Tolk keyboard rules could not be loaded", error);
        }
    }

    String convert(String latin, boolean commit) {
        String lower = latin.toLowerCase(Locale.ROOT);
        StringBuilder result = new StringBuilder();
        for (int start = 0; start < lower.length();) {
            int end = Math.min(lower.length(), start + 4);
            while (end > start + 1 && !digraphs.has(lower.substring(start, end))) end--;
            String token = lower.substring(start, end);
            String output = digraphs.optString(token, letters.optString(token, token));
            if ("y".equals(token) && result.length() > 0
                    && consonants.indexOf(Character.toLowerCase(result.charAt(result.length() - 1))) >= 0) {
                output = "ы";
            }
            result.append(Character.isUpperCase(latin.charAt(start)) ? output.toUpperCase(Locale.ROOT) : output);
            start = end;
        }

        String preview = result.toString();
        String corrected = commit ? corrections.optString(preview.toLowerCase(Locale.ROOT), "") : "";
        if (corrected.isEmpty()) return preview;
        if (preview.equals(preview.toUpperCase(Locale.ROOT))) return corrected.toUpperCase(Locale.ROOT);
        return Character.isUpperCase(preview.charAt(0))
                ? corrected.substring(0, 1).toUpperCase(Locale.ROOT) + corrected.substring(1)
                : corrected;
    }
}
