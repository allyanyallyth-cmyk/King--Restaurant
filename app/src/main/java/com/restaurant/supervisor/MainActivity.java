package com.restaurant.supervisor;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Color;
import android.graphics.pdf.PdfDocument;
import android.os.Bundle;
import android.view.View;
import android.webkit.JavascriptInterface;
import android.webkit.WebChromeClient;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.Toast;
import androidx.core.content.FileProvider;
import java.io.File;
import java.io.FileOutputStream;
import java.nio.charset.StandardCharsets;

public class MainActivity extends Activity {
    private WebView webView;

    @Override public void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        getWindow().setStatusBarColor(Color.rgb(20,35,31));
        getWindow().setNavigationBarColor(Color.rgb(20,35,31));
        webView = new WebView(this);
        webView.setBackgroundColor(Color.rgb(243,245,242));
        WebSettings settings=webView.getSettings();
        settings.setJavaScriptEnabled(true);
        settings.setDomStorageEnabled(true);
        settings.setDatabaseEnabled(true);
        settings.setAllowFileAccess(true);
        settings.setAllowContentAccess(true);
        settings.setJavaScriptCanOpenWindowsAutomatically(false);
        settings.setSupportMultipleWindows(false);
        webView.addJavascriptInterface(new AndroidBridge(),"AndroidBridge");
        webView.setWebChromeClient(new WebChromeClient());
        webView.setWebViewClient(new WebViewClient());
        setContentView(webView);
        webView.loadUrl("file:///android_asset/index.html");
    }

    private class AndroidBridge {
        @JavascriptInterface public void sharePdf(String html,String filename) {
            runOnUiThread(() -> createAndSharePdf(html,filename));
        }
        @JavascriptInterface public void shareWhatsAppText(String text) {
            runOnUiThread(() -> shareTextToWhatsApp(text));
        }
        @JavascriptInterface public void shareBackup(String json) {
            runOnUiThread(() -> createAndShareBackup(json));
        }
        @JavascriptInterface public void chooseBackup() {
            runOnUiThread(() -> openBackupPicker());
        }
    }

    private static final int REQUEST_RESTORE_BACKUP = 4107;

    private void openBackupPicker() {
        Intent pick = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        pick.addCategory(Intent.CATEGORY_OPENABLE);
        pick.setType("application/json");
        pick.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        try { startActivityForResult(pick, REQUEST_RESTORE_BACKUP); }
        catch (Exception ex) { Toast.makeText(this, "تعذر فتح ملفات الجهاز", Toast.LENGTH_LONG).show(); }
    }

    @Override protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode != REQUEST_RESTORE_BACKUP || resultCode != RESULT_OK || data == null || data.getData() == null) return;
        try (java.io.InputStream input = getContentResolver().openInputStream(data.getData());
             java.io.ByteArrayOutputStream output = new java.io.ByteArrayOutputStream()) {
            if (input == null) throw new java.io.IOException("تعذر قراءة الملف");
            byte[] buffer = new byte[8192]; int count;
            while ((count = input.read(buffer)) != -1) {
                output.write(buffer, 0, count);
                if (output.size() > 10 * 1024 * 1024) throw new java.io.IOException("حجم ملف النسخة يتجاوز 10 ميجابايت");
            }
            String json = new String(output.toByteArray(), StandardCharsets.UTF_8);
            webView.evaluateJavascript("applyBackup(" + org.json.JSONObject.quote(json) + ")", null);
        } catch (Exception ex) {
            Toast.makeText(this, "تعذرت قراءة النسخة الاحتياطية: " + ex.getMessage(), Toast.LENGTH_LONG).show();
        }
    }

    private void shareTextToWhatsApp(String text) {
        try {
            Intent send = new Intent(Intent.ACTION_SEND);
            send.setType("text/plain");
            send.putExtra(Intent.EXTRA_TEXT, text == null ? "" : text);
            send.setPackage("com.whatsapp");
            try {
                startActivity(send);
            } catch (android.content.ActivityNotFoundException noWhatsApp) {
                Intent chooser = new Intent(Intent.ACTION_SEND);
                chooser.setType("text/plain");
                chooser.putExtra(Intent.EXTRA_TEXT, text == null ? "" : text);
                startActivity(Intent.createChooser(chooser, "إرسال التقرير النصي"));
            }
        } catch (Exception ex) {
            Toast.makeText(this, "تعذر فتح واتساب: " + ex.getMessage(), Toast.LENGTH_LONG).show();
        }
    }

    private void createAndShareBackup(String json) {
        try {
            File dir=new File(getCacheDir(),"shared");
            if(!dir.exists())dir.mkdirs();
            File out=new File(dir,"restaurant-backup-"+System.currentTimeMillis()+".json");
            try(FileOutputStream stream=new FileOutputStream(out)){
                stream.write(json.getBytes(StandardCharsets.UTF_8));
            }
            android.net.Uri uri=FileProvider.getUriForFile(this,getPackageName()+".fileprovider",out);
            Intent send=new Intent(Intent.ACTION_SEND);
            send.setType("application/json");
            send.putExtra(Intent.EXTRA_STREAM,uri);
            send.putExtra(Intent.EXTRA_SUBJECT,"نسخة احتياطية من بيانات المطعم");
            send.putExtra(Intent.EXTRA_TEXT,"احتفظ بهذا الملف لاستعادة بيانات المطعم عند الحاجة.");
            send.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            startActivity(Intent.createChooser(send,"حفظ أو مشاركة النسخة الاحتياطية"));
        } catch(Exception ex) {
            Toast.makeText(this,"تعذر إنشاء النسخة الاحتياطية: "+ex.getMessage(),Toast.LENGTH_LONG).show();
        }
    }

    private void createAndSharePdf(String html,String filename) {
        WebView pdfView=new WebView(this);
        pdfView.getSettings().setJavaScriptEnabled(false);
        pdfView.setBackgroundColor(Color.WHITE);
        pdfView.setWebViewClient(new WebViewClient(){
            @Override public void onPageFinished(WebView view,String url) {
                view.post(() -> {
                    try {
                        int width=794;
                        view.measure(View.MeasureSpec.makeMeasureSpec(width,View.MeasureSpec.EXACTLY),
                                View.MeasureSpec.makeMeasureSpec(0,View.MeasureSpec.UNSPECIFIED));
                        int height=Math.max(view.getMeasuredHeight(),1123);
                        view.layout(0,0,width,height);
                        float scale=595f/width;
                        int pageHeightPx=(int)(842f/scale);
                        int pages=(int)Math.ceil(height/(double)pageHeightPx);
                        PdfDocument document=new PdfDocument();
                        for(int i=0;i<pages;i++){
                            PdfDocument.Page page=document.startPage(new PdfDocument.PageInfo.Builder(595,842,i+1).create());
                            page.getCanvas().save();
                            page.getCanvas().scale(scale,scale);
                            page.getCanvas().translate(0,-i*pageHeightPx);
                            view.draw(page.getCanvas());
                            page.getCanvas().restore();
                            document.finishPage(page);
                        }
                        File dir=new File(getCacheDir(),"shared");
                        if(!dir.exists())dir.mkdirs();
                        String safe=filename==null?"Restaurant-Report.pdf":filename.replaceAll("[^A-Za-z0-9._-]","_");
                        if(!safe.toLowerCase().endsWith(".pdf"))safe+=".pdf";
                        File out=new File(dir,safe);
                        try(FileOutputStream stream=new FileOutputStream(out)){document.writeTo(stream);}
                        document.close();
                        android.net.Uri uri=FileProvider.getUriForFile(MainActivity.this,getPackageName()+".fileprovider",out);
                        Intent send=new Intent(Intent.ACTION_SEND);
                        send.setType("application/pdf");
                        send.putExtra(Intent.EXTRA_STREAM,uri);
                        send.putExtra(Intent.EXTRA_SUBJECT,"تقرير المطعم");
                        send.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
                        send.setPackage("com.whatsapp");
                        try {
                            startActivity(send);
                        } catch (android.content.ActivityNotFoundException noWhatsApp) {
                            Intent chooser=new Intent(Intent.ACTION_SEND);
                            chooser.setType("application/pdf");
                            chooser.putExtra(Intent.EXTRA_STREAM,uri);
                            chooser.putExtra(Intent.EXTRA_SUBJECT,"تقرير المطعم");
                            chooser.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
                            startActivity(Intent.createChooser(chooser,"مشاركة تقرير PDF"));
                        }
                    } catch(Exception ex) {
                        Toast.makeText(MainActivity.this,"تعذر إنشاء ملف PDF: "+ex.getMessage(),Toast.LENGTH_LONG).show();
                    } finally {
                        view.destroy();
                    }
                });
            }
        });
        pdfView.loadDataWithBaseURL(null,html,"text/html","UTF-8",null);
    }

    @Override public void onBackPressed() {
        if(webView!=null&&webView.canGoBack())webView.goBack();else super.onBackPressed();
    }
    @Override protected void onDestroy() {
        if(webView!=null){webView.destroy();webView=null;}
        super.onDestroy();
    }
}
