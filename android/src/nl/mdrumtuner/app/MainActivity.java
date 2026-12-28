package nl.mdrumtuner.app;

import android.Manifest;
import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Bundle;
import android.provider.MediaStore;
import android.view.WindowManager;
import android.webkit.*;
import java.io.ByteArrayInputStream;
import java.io.IOException;

/** Toont de meegeleverde pagina op een eigen https-adres, zodat de WebView de microfoon toestaat. */
public class MainActivity extends Activity {
  static final String HOST = "appassets.androidplatform.net";
  static final int MIC = 1, FILE = 2;
  WebView web;
  PermissionRequest pending;
  ValueCallback<Uri[]> picker;

  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
    web = new WebView(this);
    web.setBackgroundColor(0xff0a0c0b);
    WebSettings s = web.getSettings();
    s.setJavaScriptEnabled(true);
    s.setDomStorageEnabled(true);
    s.setAllowFileAccess(false);
    s.setMediaPlaybackRequiresUserGesture(false);
    web.setWebViewClient(new WebViewClient() {
      // Alleen eigen bestanden: er gaat nooit een verzoek naar internet.
      @Override public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) {
        Uri u = r.getUrl();
        String sc = u.getScheme();
        if (!"https".equals(sc) && !"http".equals(sc)) return null;
        String p = u.getPath();
        if (HOST.equals(u.getHost())) try {
          if ("/index.html".equals(p)) return new WebResourceResponse("text/html", "utf-8", getAssets().open("index.html"));
          if ("/font.woff2".equals(p)) return new WebResourceResponse("font/woff2", null, getAssets().open("font.woff2"));
        } catch (IOException e) { /* valt door naar leeg antwoord */ }
        return new WebResourceResponse("text/plain", "utf-8", new ByteArrayInputStream(new byte[0]));
      }
      @Override public boolean shouldOverrideUrlLoading(WebView v, String url) { return !HOST.equals(Uri.parse(url).getHost()); }
    });
    web.setWebChromeClient(new WebChromeClient() {
      @Override public void onPermissionRequest(final PermissionRequest r) {
        runOnUiThread(new Runnable() { @Override public void run() {
          boolean audio = false;
          for (String x : r.getResources()) if (PermissionRequest.RESOURCE_AUDIO_CAPTURE.equals(x)) audio = true;
          if (!audio || !HOST.equals(r.getOrigin().getHost())) { r.deny(); return; }
          if (hasMic()) { allow(r); return; }
          if (pending != null) pending.deny();
          pending = r;
          requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO}, MIC);
        }});
      }
      @Override public void onPermissionRequestCanceled(PermissionRequest r) { if (r == pending) pending = null; }
      @Override public boolean onShowFileChooser(WebView v, ValueCallback<Uri[]> cb, FileChooserParams p) {
        if (picker != null) picker.onReceiveValue(null);
        picker = cb;
        if (p.isCaptureEnabled() && open(new Intent(MediaStore.Audio.Media.RECORD_SOUND_ACTION))) return true;
        Intent i = new Intent(Intent.ACTION_GET_CONTENT);
        i.addCategory(Intent.CATEGORY_OPENABLE);
        i.setType("audio/*");
        if (open(i)) return true;
        picker = null;
        return false;
      }
    });
    setContentView(web);
    web.loadUrl("https://" + HOST + "/index.html");
  }

  boolean open(Intent i) {
    try { startActivityForResult(i, FILE); return true; } catch (RuntimeException e) { return false; }
  }
  boolean hasMic() { return checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED; }
  static void allow(PermissionRequest r) { r.grant(new String[]{PermissionRequest.RESOURCE_AUDIO_CAPTURE}); }

  @Override public void onRequestPermissionsResult(int code, String[] p, int[] g) {
    if (code != MIC || pending == null) return;
    PermissionRequest r = pending;
    pending = null;
    if (hasMic()) allow(r); else r.deny();
  }
  @Override protected void onActivityResult(int code, int result, Intent d) {
    if (code != FILE || picker == null) return;
    Uri u = result == RESULT_OK && d != null ? d.getData() : null;
    picker.onReceiveValue(u == null ? null : new Uri[]{u});
    picker = null;
  }
  @Override public void onBackPressed() { if (web.canGoBack()) web.goBack(); else super.onBackPressed(); }
  @Override protected void onStop() {
    super.onStop();
    web.evaluateJavascript("window.stopMic&&stopMic()", null);
  }
  @Override protected void onDestroy() { web.destroy(); super.onDestroy(); }
}
