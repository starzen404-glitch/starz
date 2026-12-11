import Foundation

enum Scripts {
    static let mediaHandlerName = "starzMedia"

    /// Finds downloadable media and files on a page and reports them to STARZ.
    /// Streams that only exist as `blob:` URLs (DRM / adaptive streaming) are skipped:
    /// they cannot be downloaded as a file.
    static let mediaDetection = #"""
    (function () {
      if (window.__starzMediaInstalled) { return; }
      window.__starzMediaInstalled = true;
      var fileExt = /\.(mp4|m4v|mov|webm|mkv|avi|mp3|m4a|aac|wav|flac|ogg|oga|opus|pdf|zip|rar|7z|epub|dmg|apk|ipa|docx?|xlsx?|pptx?|csv)(\?|#|$)/i;
      var seen = {};
      function abs(u) { try { return new URL(u, document.baseURI).href; } catch (e) { return null; } }
      function post(list) {
        if (!list.length) { return; }
        try { window.webkit.messageHandlers.starzMedia.postMessage(list); } catch (e) {}
      }
      function scan() {
        var found = [];
        function add(u, kind, title) {
          var href = abs(u);
          if (!href || seen[href] || !/^https?:/i.test(href)) { return; }
          seen[href] = true;
          found.push({ url: href, kind: kind, title: String(title || '').trim().slice(0, 120) });
        }
        var media = document.querySelectorAll('video, audio');
        for (var i = 0; i < media.length; i++) {
          var m = media[i];
          var kind = m.tagName.toLowerCase();
          if (m.currentSrc) { add(m.currentSrc, kind, document.title); }
          if (m.getAttribute('src')) { add(m.getAttribute('src'), kind, document.title); }
          var sources = m.querySelectorAll('source[src]');
          for (var j = 0; j < sources.length; j++) { add(sources[j].getAttribute('src'), kind, document.title); }
        }
        var links = document.querySelectorAll('a[href]');
        for (var k = 0; k < links.length && k < 4000; k++) {
          var a = links[k];
          var h = a.getAttribute('href');
          if (h && (fileExt.test(h) || a.hasAttribute('download'))) {
            add(h, 'file', a.getAttribute('download') || a.textContent);
          }
        }
        post(found);
      }
      var timer = null;
      function schedule() {
        if (timer) { return; }
        timer = setTimeout(function () { timer = null; scan(); }, 900);
      }
      document.addEventListener('play', schedule, true);
      document.addEventListener('loadedmetadata', schedule, true);
      try { new MutationObserver(schedule).observe(document.documentElement, { childList: true, subtree: true }); } catch (e) {}
      scan();
    })();
    """#

    static let statsHandlerName = "starzRequests"

    /// Reports the third-party hosts a page asks for, so STARZ can count what its content blockers
    /// stopped (WebKit doesn't say). Covers elements, fetch, XHR, beacons and script-made images.
    static let blockStats = #"""
    (function () {
      if (window.__starzStatsInstalled) { return; }
      window.__starzStatsInstalled = true;
      var seen = {}, queue = [], timer = null, count = 0;
      function flush() {
        timer = null;
        if (!queue.length) { return; }
        try { window.webkit.messageHandlers.starzRequests.postMessage(queue); } catch (e) {}
        queue = [];
      }
      function note(u) {
        if (!u || count > 3000) { return; }
        var a;
        try { a = new URL(String(u), document.baseURI); } catch (e) { return; }
        if (!/^https?:$/.test(a.protocol) || a.hostname === location.hostname || seen[a.href]) { return; }
        seen[a.href] = true;
        count++;
        queue.push(a.hostname);
        if (!timer) { timer = setTimeout(flush, 800); }
      }
      var selector = 'script[src],img[src],iframe[src],frame[src],embed[src],source[src],video[src],audio[src],link[href][rel~=stylesheet],link[href][rel~=preload],object[data]';
      function scan(el) {
        if (el.nodeType !== 1) { return; }
        if (el.matches && el.matches(selector)) { note(el.src || el.href || el.data); }
        if (el.querySelectorAll) {
          var found = el.querySelectorAll(selector);
          for (var i = 0; i < found.length; i++) { note(found[i].src || found[i].href || found[i].data); }
        }
      }
      try {
        new MutationObserver(function (records) {
          for (var i = 0; i < records.length; i++) {
            var r = records[i];
            if (r.type === 'attributes') { scan(r.target); continue; }
            for (var j = 0; j < r.addedNodes.length; j++) { scan(r.addedNodes[j]); }
          }
        }).observe(document, { childList: true, subtree: true, attributes: true, attributeFilter: ['src', 'href', 'data'] });
      } catch (e) {}
      var origFetch = window.fetch;
      if (origFetch) {
        window.fetch = function (input) {
          note(input && input.url ? input.url : input);
          return origFetch.apply(this, arguments);
        };
      }
      var origOpen = XMLHttpRequest.prototype.open;
      XMLHttpRequest.prototype.open = function (method, url) {
        note(url);
        return origOpen.apply(this, arguments);
      };
      if (navigator.sendBeacon) {
        var origBeacon = navigator.sendBeacon;
        navigator.sendBeacon = function (url) {
          note(url);
          return origBeacon.apply(this, arguments);
        };
      }
      var imgSrc = Object.getOwnPropertyDescriptor(HTMLImageElement.prototype, 'src');
      if (imgSrc && imgSrc.set) {
        Object.defineProperty(HTMLImageElement.prototype, 'src', {
          get: imgSrc.get,
          set: function (v) { note(v); imgSrc.set.call(this, v); },
          configurable: true, enumerable: imgSrc.enumerable
        });
      }
    })();
    """#

    static func errorPage(title: String, message: String, url: URL?) -> String {
        let safeTitle = escape(title)
        let safeMessage = escape(message)
        let link = url.map { "<a class=\"btn\" href=\"\(escape($0.absoluteString))\">Try Again</a>" } ?? ""
        let host = escape(url?.host ?? "")
        return """
        <!DOCTYPE html>
        <html><head><meta name="viewport" content="width=device-width, initial-scale=1">
        <meta name="color-scheme" content="dark">
        <title>\(safeTitle)</title>
        <style>
          html,body{margin:0;height:100%;background:#131214;color:#F2EDEF;
            font:-apple-system-body;font-family:-apple-system,system-ui,sans-serif;}
          .wrap{min-height:100%;display:flex;flex-direction:column;align-items:center;justify-content:center;
            padding:32px;box-sizing:border-box;text-align:center}
          .star{width:54px;height:54px;margin-bottom:22px;filter:drop-shadow(0 0 14px rgba(216,144,159,.55))}
          h1{font-size:22px;font-weight:600;margin:0 0 10px}
          p{color:#A79FA4;font-size:15px;line-height:1.5;max-width:420px;margin:0 0 6px}
          .host{color:#6F686D;font-size:13px;margin-bottom:26px}
          .btn{display:inline-block;background:linear-gradient(135deg,#E7A9B6,#D08696);color:#24161A;
            text-decoration:none;font-weight:600;font-size:16px;padding:14px 34px;border-radius:999px}
        </style></head>
        <body><div class="wrap">
          <svg class="star" viewBox="0 0 100 100"><path fill="#D8909F"
            d="M50 0 C53 47 53 47 100 50 C53 53 53 53 50 100 C47 53 47 53 0 50 C47 47 47 47 50 0Z"/></svg>
          <h1>\(safeTitle)</h1>
          <p>\(safeMessage)</p>
          <div class="host">\(host)</div>
          \(link)
        </div></body></html>
        """
    }

    private static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
