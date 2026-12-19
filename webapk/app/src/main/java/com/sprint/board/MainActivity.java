package com.sprint.board;
import android.app.Activity;import android.content.Intent;import android.net.Uri;import android.os.Bundle;
import android.webkit.*;import androidx.webkit.WebViewAssetLoader;
public class MainActivity extends Activity{
  private WebView w;private ValueCallback<Uri[]> pick;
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
    setContentView(w);
    if(b!=null)w.restoreState(b);else w.loadUrl("https://appassets.androidplatform.net/assets/site/index.html");}
  @Override protected void onActivityResult(int q,int c,Intent d){if(q==7&&pick!=null){pick.onReceiveValue(WebChromeClient.FileChooserParams.parseResult(c,d));pick=null;}else super.onActivityResult(q,c,d);}
  @Override protected void onSaveInstanceState(Bundle o){super.onSaveInstanceState(o);w.saveState(o);}
  @Override public void onBackPressed(){if(w.canGoBack())w.goBack();else super.onBackPressed();}
}
