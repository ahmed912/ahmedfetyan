package com.sprint.board;
import android.app.Activity;import android.content.Intent;import android.net.Uri;import android.os.Bundle;
import android.webkit.*;import android.widget.*;import android.view.*;import android.graphics.drawable.GradientDrawable;import java.net.*;import java.io.*;import org.json.*;import androidx.webkit.WebViewAssetLoader;
public class MainActivity extends Activity{
  private WebView w;private TextView pill;private FrameLayout root;
  static final String SB="https://nycgqujjlwwhomuuudnx.supabase.co",SK="sb_publishable_TsoK2XSajUiINQtl-st1_g_Y-ykHIBR";private ValueCallback<Uri[]> pick;
  @Override protected void onCreate(Bundle b){super.onCreate(b);
    final WebViewAssetLoader L=new WebViewAssetLoader.Builder().addPathHandler("/assets/",new WebViewAssetLoader.AssetsPathHandler(this)).build();
    w=new WebView(this);WebSettings s=w.getSettings();s.setJavaScriptEnabled(true);s.setDomStorageEnabled(true);s.setDatabaseEnabled(true);
    s.setAllowFileAccess(false);s.setMediaPlaybackRequiresUserGesture(false);
    w.setWebViewClient(new WebViewClient(){
      @Override public WebResourceResponse shouldInterceptRequest(WebView v,WebResourceRequest r){return L.shouldInterceptRequest(r.getUrl());}
      @Override public boolean shouldOverrideUrlLoading(WebView v,WebResourceRequest r){Uri u=r.getUrl();if("appassets.androidplatform.net".equals(u.getHost()))return false;try{startActivity(new Intent(Intent.ACTION_VIEW,u));}catch(Exception e){}return true;}});
    w.setWebChromeClient(new WebChromeClient(){
      @Override public boolean onShowFileChooser(WebView v,ValueCallback<Uri[]> cb,FileChooserParams p){if(pick!=null)pick.onReceiveValue(null);pick=cb;
        try{startActivityForResult(p.createIntent(),7);}catch(Exception e){pick=null;return false;}return true;}});
    root=new FrameLayout(this);root.addView(w);
    pill=new TextView(this);pill.setTextColor(0xFF0E1013);pill.setTextSize(14);pill.setPadding(40,18,40,18);
    GradientDrawable g=new GradientDrawable();g.setColor(0xFF9FB7FF);g.setCornerRadius(60);pill.setBackground(g);pill.setVisibility(View.GONE);
    FrameLayout.LayoutParams lp=new FrameLayout.LayoutParams(-2,-2,Gravity.TOP|Gravity.CENTER_HORIZONTAL);lp.topMargin=90;root.addView(pill,lp);
    setContentView(root);
    if(b!=null)w.restoreState(b);else w.loadUrl("https://appassets.androidplatform.net/assets/site/index.html");}
  @Override protected void onActivityResult(int q,int c,Intent d){if(q==7&&pick!=null){pick.onReceiveValue(WebChromeClient.FileChooserParams.parseResult(c,d));pick=null;}else super.onActivityResult(q,c,d);}
  @Override protected void onResume(){super.onResume();checkUpdate();}
  void checkUpdate(){new Thread(()->{try{
    HttpURLConnection c=(HttpURLConnection)new URL(SB+"/rest/v1/board_release?select=version_code,version_name,url&order=version_code.desc&limit=1").openConnection();
    c.setRequestProperty("apikey",SK);c.setRequestProperty("Authorization","Bearer "+SK);c.setConnectTimeout(8000);c.setReadTimeout(8000);
    BufferedReader r=new BufferedReader(new InputStreamReader(c.getInputStream()));StringBuilder b=new StringBuilder();String l;while((l=r.readLine())!=null)b.append(l);
    JSONArray a=new JSONArray(b.toString());if(a.length()==0)return;JSONObject o=a.getJSONObject(0);
    final int code=o.getInt("version_code");final String name=o.getString("version_name"),url=o.getString("url");
    if(code>BuildConfig.VERSION_CODE&&url.startsWith("https://"))runOnUiThread(()->{pill.setText("Update to "+name);pill.setVisibility(View.VISIBLE);
      pill.setOnClickListener(v->{try{startActivity(new Intent(Intent.ACTION_VIEW,Uri.parse(url)));}catch(Exception e){}});});
    else runOnUiThread(()->pill.setVisibility(View.GONE));
  }catch(Exception e){}}).start();}
  @Override protected void onSaveInstanceState(Bundle o){super.onSaveInstanceState(o);w.saveState(o);}
  @Override public void onBackPressed(){if(w.canGoBack())w.goBack();else super.onBackPressed();}
}
