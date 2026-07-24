/// The dashboard web page served at GET /. Fully self-contained (inline
/// CSS/JS, no external resources); fetches /api.json every 5 seconds.
public enum Dashboard {
    public static let html: String = #"""
    <!doctype html>
    <html lang="en">
    <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Fridge</title>
    <style>
      :root {
        --bg: #0e1116;
        --panel: #161b23;
        --text: #e8edf4;
        --dim: #8a94a3;
        --accent: #4cc2ff;
        --stale: #ff5d5d;
      }
      * { margin: 0; padding: 0; box-sizing: border-box; }
      html, body { height: 100%; }
      body {
        background: var(--bg);
        color: var(--text);
        font-family: -apple-system, "Segoe UI", Roboto, "Helvetica Neue", sans-serif;
        display: flex;
        align-items: center;
        justify-content: center;
      }
      main { text-align: center; padding: 4vmin; width: 100%; max-width: 640px; }
      #tempF {
        font-size: 28vmin;
        font-weight: 200;
        line-height: 1;
        font-variant-numeric: tabular-nums;
        letter-spacing: -0.02em;
      }
      #tempF .unit { font-size: 0.35em; color: var(--dim); font-weight: 300; }
      #secondary {
        margin-top: 2vmin;
        font-size: 6vmin;
        color: var(--dim);
        font-variant-numeric: tabular-nums;
      }
      #secondary b { color: var(--text); font-weight: 500; }
      #spark {
        display: block;
        width: 100%;
        height: 12vmin;
        margin-top: 5vmin;
        background: var(--panel);
        border-radius: 1.5vmin;
      }
      #sparkLabel { margin-top: 1vmin; font-size: 2.8vmin; color: var(--dim); }
      #status { margin-top: 3vmin; font-size: 3vmin; color: var(--dim); }
      body.stale #status { color: var(--stale); font-weight: 600; }
      body.stale #tempF, body.stale #secondary { opacity: 0.35; }
    </style>
    </head>
    <body class="stale">
    <main>
      <div id="tempF">--<span class="unit">°F</span></div>
      <div id="secondary"><b id="tempC">--</b> °C &nbsp;·&nbsp; <b id="rh">--</b> % RH</div>
      <svg id="spark" viewBox="0 0 400 60" preserveAspectRatio="none" aria-hidden="true"></svg>
      <div id="sparkLabel"></div>
      <div id="status">waiting for data…</div>
    </main>
    <script>
    (function () {
      var INTERVAL_MS = 5000;
      var lastOk = 0;

      function fmtSpan(seconds) {
        if (seconds < 90) return Math.round(seconds) + " s";
        if (seconds < 5400) return Math.round(seconds / 60) + " min";
        return (seconds / 3600).toFixed(1) + " h";
      }

      function drawSpark(history, intervalS) {
        var svg = document.getElementById("spark");
        var label = document.getElementById("sparkLabel");
        if (!history || history.length < 2) { svg.innerHTML = ""; label.textContent = ""; return; }
        var f = history.map(function (p) { return p.c * 9 / 5 + 32; });
        var min = Math.min.apply(null, f), max = Math.max.apply(null, f);
        var pad = Math.max((max - min) * 0.15, 0.5);
        min -= pad; max += pad;
        var W = 400, H = 60;
        var pts = f.map(function (v, i) {
          var x = (i / (f.length - 1)) * W;
          var y = H - ((v - min) / (max - min)) * H;
          return x.toFixed(1) + "," + y.toFixed(1);
        }).join(" ");
        svg.innerHTML = '<polyline points="' + pts +
          '" fill="none" stroke="#4cc2ff" stroke-width="2" vector-effect="non-scaling-stroke"/>';
        label.textContent = "last " + fmtSpan((history.length - 1) * intervalS) +
          " · " + (Math.min.apply(null, f)).toFixed(1) + "–" + (Math.max.apply(null, f)).toFixed(1) + " °F";
      }

      function render(d) {
        var has = d.temperature_f !== null && d.temperature_f !== undefined;
        if (has) {
          document.getElementById("tempF").innerHTML =
            d.temperature_f.toFixed(1) + '<span class="unit">°F</span>';
          document.getElementById("tempC").textContent = d.temperature_c.toFixed(1);
          document.getElementById("rh").textContent = d.humidity.toFixed(1);
        }
        drawSpark(d.history, d.interval_s || 30);
      }

      function setFresh() {
        lastOk = Date.now();
        document.body.classList.remove("stale");
        document.getElementById("status").textContent =
          "updated " + new Date().toLocaleTimeString();
      }

      function setStale() {
        document.body.classList.add("stale");
        var ago = lastOk ? Math.round((Date.now() - lastOk) / 1000) + " s ago" : "never";
        document.getElementById("status").textContent = "STALE — last update " + ago;
      }

      function tick() {
        fetch('/api.json', { cache: "no-store" })
          .then(function (r) { if (!r.ok) throw new Error(r.status); return r.json(); })
          .then(function (d) {
            render(d);
            if (d.temperature_f === null) { setStale(); } else { setFresh(); }
          })
          .catch(setStale);
      }

      tick();
      setInterval(tick, INTERVAL_MS);
    })();
    </script>
    </body>
    </html>
    """#
}
