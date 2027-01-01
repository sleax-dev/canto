# Can this engine play what Apple sends? Protected AAC in fragmented MP4, asked of WebView2 on a real Windows.
$ErrorActionPreference = "Stop"
$dir = Join-Path $env:RUNNER_TEMP "probe"; New-Item -ItemType Directory -Force $dir | Out-Null
Invoke-WebRequest "https://www.nuget.org/api/v2/package/Microsoft.Web.WebView2" -OutFile "$dir\wv.zip"
Expand-Archive "$dir\wv.zip" "$dir\wv" -Force
$net = Get-ChildItem "$dir\wv\lib" -Directory | Where-Object Name -like "net4*" | Select-Object -First 1
Copy-Item "$($net.FullName)\*.dll" $dir
Copy-Item "$dir\wv\runtimes\win-x64\native\WebView2Loader.dll" $dir
@'
using System; using System.Threading.Tasks; using System.Windows.Forms; using Microsoft.Web.WebView2.WinForms; using Microsoft.Web.WebView2.Core;
static class P { [STAThread] static void Main() {
  var f = new Form { ShowInTaskbar = false, Opacity = 0 }; var w = new WebView2 { Dock = DockStyle.Fill }; f.Controls.Add(w);
  f.Load += async (s, e) => { try {
    var env = await CoreWebView2Environment.CreateAsync(null, System.IO.Path.Combine(System.IO.Path.GetTempPath(), "wvprobe"), new CoreWebView2EnvironmentOptions("--autoplay-policy=no-user-gesture-required"));
    await w.EnsureCoreWebView2Async(env); Console.WriteLine("WebView2 " + env.BrowserVersionString);
    var done = new TaskCompletionSource<bool>(); w.NavigationCompleted += (a, b) => done.TrySetResult(true); w.CoreWebView2.Navigate("https://music.apple.com/us/new"); await done.Task;
    w.CoreWebView2.WebMessageReceived += (a, b) => { Console.WriteLine(b.TryGetWebMessageAsString()); Application.Exit(); };
    await w.ExecuteScriptAsync(@"(async()=>{const o=[];for(const c of ['audio/mp4; codecs=""mp4a.40.2""','audio/mp4; codecs=""alac""'])o.push(c+' '+MediaSource.isTypeSupported(c));
      for(const k of ['com.widevine.alpha','com.microsoft.playready','com.microsoft.playready.recommendation']){try{await navigator.requestMediaKeySystemAccess(k,[{initDataTypes:['cenc','keyids'],audioCapabilities:[{contentType:'audio/mp4; codecs=""mp4a.40.2""'}]}]);o.push(k+' VAR')}catch(e){o.push(k+' yok: '+e.name)}}
      o.push('passkey '+await Promise.race([PublicKeyCredential.isUserVerifyingPlatformAuthenticatorAvailable().then(String),new Promise(r=>setTimeout(()=>r('cevap yok'),3000))]));chrome.webview.postMessage(o.join('\n'))})()");
  } catch (Exception x) { Console.WriteLine("HATA " + x); Application.Exit(); } };
  var t = new Timer { Interval = 60000 }; t.Tick += (a, b) => { Console.WriteLine("sure doldu"); Application.Exit(); }; t.Start(); Application.Run(f); } }
'@ | Set-Content "$dir\p.cs"
$csc = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
& $csc /nologo /platform:x64 "/out:$dir\p.exe" "/r:$dir\Microsoft.Web.WebView2.Core.dll" "/r:$dir\Microsoft.Web.WebView2.WinForms.dll" /r:System.Windows.Forms.dll "$dir\p.cs"
Push-Location $dir; & .\p.exe | Out-Host; Pop-Location
