/* SkyGram (СкайГрам) — оформление и фирменные элементы поверх Telegram Web.
   Скрипт только меняет стили, добавляет косметическую галочку создателя @pachadurovtg
   и помогает нативной панели вкладок. Он не читает переписку и ничего не отправляет наружу. */
(function () {
  'use strict';

  var STYLE_ID = 'skygram-style';
  var BADGE_ID = 'skygram-badge';
  var CREATOR_USERNAME = 'pachadurovtg';
  var CREATOR_LABEL = 'Создатель SkyGram';
  var VERSION = '2.0';
  var current = null;
  var creatorObserver = null;
  var creatorTimer = null;
  var stateTimer = null;
  var lastReportedState = '';

  var DEFAULTS = {
    theme: 'sky', accent: 'auto', bubble: 'glass', chatBg: 'sky', font: 'rounded',
    radius: 20, glow: false, squareAvatars: false, hideStories: false,
    noAnimations: false, glass: false, badge: false
  };

  var THEMES = {
    sky: {
      dark: true, accent: '#8fa6ff', outAccent: '#c6d2ff',
      bg: '#4a66dc', surface: '#33499f', msg: '#2c3d8b', out: '#5e79f0',
      text: '#f6f8ff', subtext: '#bdc9ff', border: '#5169cf', secondary: '#8097ea',
      input: '#3a52b4', menu: 'rgba(38,54,126,.97)', green: '#62e6b4', danger: '#ff6b8a', saved: '#a4b7ff'
    },
    tg: null,
    neon: {
      dark: true, accent: '#ff2d95', outAccent: '#ff86c8',
      bg: '#080a16', surface: '#10142b', msg: '#181d3a', out: '#361546',
      text: '#f5f2ff', subtext: '#a79fc9', border: '#252a52', secondary: '#5d6691',
      input: '#0d1124', menu: 'rgba(14,18,38,.94)', green: '#3dffb0', danger: '#ff5c7a', saved: '#ff2d95'
    },
    cyber: {
      dark: true, accent: '#00e5ff', outAccent: '#7af4ff',
      bg: '#03070f', surface: '#081420', msg: '#0c1d2d', out: '#0b3442',
      text: '#eefcff', subtext: '#8fb3c4', border: '#143246', secondary: '#4f7b90',
      input: '#07111b', menu: 'rgba(9,22,34,.94)', green: '#38ffd0', danger: '#ff4d7a', saved: '#00e5ff'
    },
    sunset: {
      dark: true, accent: '#ff7a59', outAccent: '#ffb38a',
      bg: '#170b18', surface: '#251224', msg: '#31182e', out: '#571f3c',
      text: '#fff3ee', subtext: '#c9a5b8', border: '#48253f', secondary: '#8c6076',
      input: '#1d0e1d', menu: 'rgba(33,16,33,.94)', green: '#7fe3a1', danger: '#ff5964', saved: '#ffb84d'
    },
    matrix: {
      dark: true, accent: '#39ff88', outAccent: '#9cffc2',
      bg: '#020a05', surface: '#06130a', msg: '#0a1f11', out: '#0e3a22',
      text: '#eafff1', subtext: '#84b896', border: '#164225', secondary: '#4b7a5b',
      input: '#051008', menu: 'rgba(6,20,11,.94)', green: '#39ff88', danger: '#ff6b6b', saved: '#39ff88'
    },
    midnight: {
      dark: true, accent: '#6ea8ff', outAccent: '#a9cbff',
      bg: '#060b16', surface: '#0c1424', msg: '#131e34', out: '#1a3a67',
      text: '#f0f5ff', subtext: '#93a6c9', border: '#1d2d4a', secondary: '#566a8c',
      input: '#0a1120', menu: 'rgba(11,19,34,.94)', green: '#6fe3b0', danger: '#ff607f', saved: '#6ea8ff'
    },
    light: {
      dark: false, accent: '#6c5ce7', outAccent: '#6c5ce7',
      bg: '#f2f1fa', surface: '#ffffff', msg: '#ffffff', out: '#e9e4ff',
      text: '#17142b', subtext: '#6d6889', border: '#dedaf0', secondary: '#b6b1d0',
      input: '#ffffff', menu: 'rgba(255,255,255,.95)', green: '#0f9d6a', danger: '#e0445a', saved: '#6c5ce7'
    }
  };

  var CHAT_BGS = {
    sky: 'radial-gradient(circle at 14% 10%, rgba(255,255,255,.24), transparent 30%), radial-gradient(circle at 86% 18%, rgba(167,186,255,.42), transparent 40%), radial-gradient(circle at 45% 100%, rgba(28,45,124,.58), transparent 62%), linear-gradient(168deg,#5d7cf0 0%,#4965da 46%,#3449ad 100%)',
    aurora: 'radial-gradient(circle at 12% 8%, rgba(0,229,255,.36), transparent 42%), radial-gradient(circle at 88% 18%, rgba(255,45,135,.34), transparent 44%), radial-gradient(circle at 52% 100%, rgba(123,92,255,.42), transparent 52%), linear-gradient(160deg,#080b1a 0%,#101534 55%,#090c1c 100%)',
    neon: 'radial-gradient(circle at 50% 0%, rgba(255,45,135,.40), transparent 52%), radial-gradient(circle at 0% 100%, rgba(0,229,255,.36), transparent 50%), radial-gradient(circle at 100% 85%, rgba(125,92,255,.34), transparent 48%), linear-gradient(160deg,#070916 0%,#0d1230 60%,#070916 100%)',
    sunset: 'radial-gradient(circle at 20% 15%, rgba(255,180,90,.46), transparent 44%), radial-gradient(circle at 85% 25%, rgba(255,90,120,.44), transparent 46%), radial-gradient(circle at 50% 100%, rgba(120,40,160,.42), transparent 55%), linear-gradient(170deg,#1b0a22 0%,#3a123a 45%,#160b20 100%)',
    space: 'radial-gradient(circle at 12% 22%, rgba(255,255,255,.9) 0 1px, transparent 1.6px), radial-gradient(circle at 78% 14%, rgba(255,255,255,.8) 0 1px, transparent 1.5px), radial-gradient(circle at 42% 38%, rgba(255,255,255,.65) 0 1px, transparent 1.4px), radial-gradient(circle at 88% 58%, rgba(255,255,255,.8) 0 1px, transparent 1.6px), radial-gradient(circle at 22% 72%, rgba(255,255,255,.7) 0 1px, transparent 1.5px), radial-gradient(circle at 60% 86%, rgba(255,255,255,.6) 0 1px, transparent 1.4px), radial-gradient(circle at 70% 20%, rgba(110,168,255,.36), transparent 46%), radial-gradient(circle at 18% 80%, rgba(255,45,135,.28), transparent 48%), linear-gradient(180deg,#040611 0%,#0a1230 60%,#05070f 100%)',
    matrix: 'repeating-linear-gradient(0deg, rgba(57,255,136,.075) 0 1px, transparent 1px 28px), repeating-linear-gradient(90deg, rgba(57,255,136,.055) 0 1px, transparent 1px 28px), radial-gradient(circle at 50% 8%, rgba(57,255,136,.28), transparent 52%), radial-gradient(circle at 50% 100%, rgba(0,120,70,.30), transparent 55%), linear-gradient(180deg,#020a05 0%,#04120a 100%)'
  };

  var FONTS = {
    system: "-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Segoe UI', Roboto, Arial, sans-serif",
    rounded: "ui-rounded, 'SF Pro Rounded', 'Avenir Next', 'Segoe UI', sans-serif",
    mono: "ui-monospace, 'SF Mono', Menlo, Consolas, monospace",
    serif: "ui-serif, Georgia, 'Times New Roman', serif"
  };

  var VERIFIED_SVG = '<svg viewBox="0 0 24 24" aria-hidden="true"><path fill="#ffffff" d="M9.6 16.6 5.4 12.4l1.7-1.7 2.5 2.5 7.3-7.3 1.7 1.7z"/></svg>';
  var STAR_SVG = '<svg viewBox="0 0 24 24" aria-hidden="true"><path fill="#ffffff" d="m12 2.6 2.8 5.9 6.4.9-4.7 4.5 1.2 6.4L12 17.3l-5.7 3 1.2-6.4L2.8 9.4l6.4-.9z"/></svg>';

  function clamp01(x) { return Math.max(0, Math.min(1, x)); }
  function normHex(hex) {
    if (typeof hex !== 'string') return null;
    var h = hex.trim();
    if (/^#[0-9a-fA-F]{3}$/.test(h)) h = '#' + h[1] + h[1] + h[2] + h[2] + h[3] + h[3];
    return /^#[0-9a-fA-F]{6}$/.test(h) ? h.toLowerCase() : null;
  }
  function toRgb(hex) {
    var h = normHex(hex) || '#000000';
    return [parseInt(h.slice(1, 3), 16), parseInt(h.slice(3, 5), 16), parseInt(h.slice(5, 7), 16)];
  }
  function rgbToHex(rgb) {
    return '#' + rgb.map(function (v) {
      var s = Math.max(0, Math.min(255, Math.round(v))).toString(16);
      return s.length < 2 ? '0' + s : s;
    }).join('');
  }
  function mix(a, b, weightA) {
    var x = toRgb(a), y = toRgb(b), t = clamp01(weightA);
    return rgbToHex([x[0] * t + y[0] * (1 - t), x[1] * t + y[1] * (1 - t), x[2] * t + y[2] * (1 - t)]);
  }
  function lighten(hex, t) { return mix(hex, '#ffffff', 1 - clamp01(t)); }
  function darken(hex, t) { return mix(hex, '#000000', 1 - clamp01(t)); }
  function rgba(hex, alpha) { return 'rgba(' + toRgb(hex).join(', ') + ', ' + alpha + ')'; }
  function parseColor(str) {
    if (!str) return null;
    str = String(str).trim();
    if (/^#[0-9a-fA-F]{3,8}$/.test(str)) return toRgb(str.slice(0, 7));
    var m = str.match(/rgba?\(\s*([\d.]+)[,\s]+([\d.]+)[,\s]+([\d.]+)/i);
    return m ? [+m[1], +m[2], +m[3]] : null;
  }
  function detectDark() {
    try {
      var raw = getComputedStyle(document.documentElement).getPropertyValue('--primary-text-color');
      var c = parseColor(raw);
      if (c) return (0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]) > 150;
    } catch (e) {}
    try { return !!(window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches); } catch (e) {}
    return false;
  }
  function isVisible(el) {
    if (!el || el.nodeType !== 1) return false;
    try {
      var cs = getComputedStyle(el);
      if (cs.display === 'none' || cs.visibility === 'hidden' || cs.opacity === '0') return false;
      var r = el.getBoundingClientRect();
      return r.width > 1 && r.height > 1;
    } catch (e) { return false; }
  }

  function normalize(cfg) {
    var c = {};
    for (var k in DEFAULTS) c[k] = (cfg && cfg[k] !== undefined && cfg[k] !== null) ? cfg[k] : DEFAULTS[k];
    if (!THEMES.hasOwnProperty(c.theme)) c.theme = 'sky';
    if (!FONTS.hasOwnProperty(c.font)) c.font = 'system';
    if (!CHAT_BGS.hasOwnProperty(c.chatBg)) c.chatBg = 'default';
    if (['default', 'neon', 'glass', 'minimal'].indexOf(c.bubble) < 0) c.bubble = 'default';
    if (!(c.accent === 'auto' || normHex(c.accent))) c.accent = 'auto';
    c.radius = Math.max(4, Math.min(28, Number(c.radius) || 20));
    return c;
  }

  function buildCss(cfg) {
    var theme = THEMES[cfg.theme] || null;
    var explicitAccent = cfg.accent !== 'auto' ? normHex(cfg.accent) : null;
    var accent = explicitAccent || (theme ? theme.accent : null);
    var dark = theme ? theme.dark : detectDark();
    var fallbackAccent = dark ? '#8fa6ff' : '#5b7cfa';
    var visualAccent = accent || fallbackAccent;
    var vars = {};

    function setRaw(k, v) { vars[k] = v + ' !important'; }
    function setColor(k, hex) {
      setRaw(k, hex);
      setRaw(k + '-rgb', toRgb(hex).join(', '));
    }

    if (theme) {
      setColor('--surface-color', theme.surface);
      setColor('--background-color', theme.bg);
      setColor('--body-background-color', theme.bg);
      setColor('--message-background-color', theme.msg);
      setColor('--message-out-background-color', theme.out);
      setColor('--primary-text-color', theme.text);
      setColor('--secondary-text-color', theme.subtext);
      setColor('--primary-color', theme.accent);
      setColor('--link-color', theme.accent);
      setColor('--saved-color', theme.saved || theme.accent);
      setColor('--message-out-primary-color', theme.outAccent || lighten(theme.accent, 0.3));
      setColor('--green-color', theme.green);
      setColor('--danger-color', theme.danger);
      setRaw('--border-color', theme.border);
      setRaw('--secondary-color', theme.secondary);
      setColor('--input-search-background-color', theme.input);
      setRaw('--menu-background-color', theme.menu);
      setRaw('--message-out-time-color', theme.dark ? 'rgba(255, 255, 255, .72)' : 'rgba(23, 20, 43, .55)');
      setRaw('--message-out-status-color', theme.outAccent || theme.accent);
    }

    var outBg = theme ? theme.out : null;
    if (explicitAccent) {
      setColor('--primary-color', explicitAccent);
      setColor('--link-color', explicitAccent);
      setColor('--saved-color', explicitAccent);
      var outAcc = dark ? lighten(explicitAccent, 0.34) : darken(explicitAccent, 0.12);
      setColor('--message-out-primary-color', outAcc);
      setRaw('--message-out-time-color', dark ? 'rgba(255, 255, 255, .72)' : 'rgba(23, 20, 43, .55)');
      setRaw('--message-out-status-color', outAcc);
      if (cfg.bubble !== 'glass') {
        outBg = dark
          ? mix(explicitAccent, theme ? theme.surface : '#1f1f1f', 0.28)
          : mix(explicitAccent, '#ffffff', 0.16);
        setColor('--message-out-background-color', outBg);
      }
    }

    if (cfg.bubble === 'neon') {
      var neonAccent = explicitAccent || (theme ? theme.accent : visualAccent);
      var neonBase = theme ? theme.surface : (dark ? '#1f1f1f' : '#ffffff');
      outBg = dark ? mix(neonAccent, neonBase, 0.30) : mix(neonAccent, '#ffffff', 0.16);
      setColor('--message-out-background-color', outBg);
    }

    var accentRgb = toRgb(visualAccent).join(', ');
    var surfaceHex = theme ? theme.surface : (dark ? '#212121' : '#ffffff');
    var surfaceRgb = toRgb(surfaceHex).join(', ');
    var inHex = theme ? theme.msg : (dark ? '#212121' : '#ffffff');

    var rules = [];
    rules.push(':root, html { --sg-accent: ' + visualAccent + '; --sg-accent-rgb: ' + accentRgb + '; --sg-radius: ' + cfg.radius + 'px; }');
    var varNames = Object.keys(vars);
    if (varNames.length) {
      rules.push(':root, html { ' + varNames.map(function (k) { return k + ': ' + vars[k] + ';'; }).join(' ') + ' }');
    }

    // Форма пузырей
    rules.push('.bubble .bubble-content, .bubble.is-in .bubble-content, .bubble.is-out .bubble-content { border-radius: var(--sg-radius) !important; }');
    if (cfg.bubble === 'minimal') {
      rules.push('.bubble .bubble-content { box-shadow: none !important; border: 1px solid rgba(128,128,128,.22) !important; }');
    }

    // Стили пузырей
    if (cfg.bubble === 'neon' || cfg.glow) {
      rules.push('.bubble.is-out .bubble-content { box-shadow: 0 0 0 1px rgba(' + accentRgb + ', .58), 0 0 18px rgba(' + accentRgb + ', .46), 0 1px 2px rgba(0,0,0,.3) !important; }');
      rules.push('.bubble.is-in .bubble-content { box-shadow: 0 0 0 1px rgba(' + accentRgb + ', .2), 0 1px 3px rgba(0,0,0,.22) !important; }');
    }
    if (cfg.bubble === 'glass') {
      var glassOut = outBg || (dark ? mix(visualAccent, '#1f1f1f', 0.28) : mix(visualAccent, '#ffffff', 0.16));
      rules.push('.bubble.is-in .bubble-content { background-color: ' + rgba(inHex, 0.74) + ' !important; -webkit-backdrop-filter: blur(16px) saturate(150%); backdrop-filter: blur(16px) saturate(150%); box-shadow: 0 0 0 1px rgba(255,255,255,.14), 0 8px 24px rgba(0,0,0,.16) !important; }');
      rules.push('.bubble.is-out .bubble-content { background-color: ' + rgba(glassOut, 0.82) + ' !important; -webkit-backdrop-filter: blur(16px) saturate(160%); backdrop-filter: blur(16px) saturate(160%); box-shadow: 0 0 0 1px rgba(' + accentRgb + ', .34), 0 8px 24px rgba(0,0,0,.2) !important; }');
    }

    // Фон чата
    if (cfg.chatBg !== 'default' && CHAT_BGS[cfg.chatBg]) {
      rules.push('.bubbles { background-image: ' + CHAT_BGS[cfg.chatBg] + ' !important; background-size: cover !important; background-position: center center !important; background-repeat: no-repeat !important; background-attachment: scroll !important; }');
    }

    // Шрифт
    if (cfg.font !== 'system' && FONTS[cfg.font]) {
      rules.push('body, button, input, textarea, select, .bubble, .chatlist, .chatlist-chat, .topbar, .sidebar-header, .menu, .popup, .chat-input { font-family: ' + FONTS[cfg.font] + ' !important; }');
    }

    // Квадратные аватары
    if (cfg.squareAvatars) {
      rules.push('.avatar { border-radius: 24% !important; overflow: hidden !important; } .avatar-photo, .avatar img { border-radius: inherit !important; }');
    }

    // Скрыть истории
    if (cfg.hideStories) {
      rules.push('.stories-list, .story, #stories-viewer { display: none !important; }');
    }

    // Отключить анимации
    if (cfg.noAnimations) {
      rules.push('*, *::before, *::after { animation-duration: .001ms !important; animation-delay: 0s !important; animation-iteration-count: 1 !important; transition-duration: .001ms !important; transition-delay: 0s !important; scroll-behavior: auto !important; }');
    }

    // Стеклянные панели
    if (cfg.glass) {
      rules.push('.topbar, .sidebar-header { background-color: rgba(' + surfaceRgb + ', .72) !important; -webkit-backdrop-filter: blur(18px) saturate(150%) !important; backdrop-filter: blur(18px) saturate(150%) !important; }');
      rules.push('.chatlist { background-color: rgba(' + surfaceRgb + ', .84) !important; }');
    }

    // Фирменная плашка SkyGram (включается переключателем)
    rules.push('#' + BADGE_ID + ' { position: fixed !important; left: 12px !important; bottom: calc(env(safe-area-inset-bottom, 0px) + 106px) !important; z-index: 2147483000 !important; pointer-events: none !important; padding: 6px 12px 6px 11px !important; border-radius: 999px !important; font: 800 11.5px/1.15 -apple-system, BlinkMacSystemFont, "SF Pro Rounded", "Segoe UI", sans-serif !important; letter-spacing: .3px !important; color: #fff !important; background: linear-gradient(135deg, rgba(143,166,255,.97), rgba(74,102,220,.95)) !important; box-shadow: 0 0 0 1px rgba(255,255,255,.22), 0 8px 22px rgba(36,58,160,.45) !important; text-shadow: 0 1px 4px rgba(20,32,96,.5) !important; white-space: nowrap !important; }');

    // Отступ списка чатов под нативную панель вкладок
    rules.push('body.sg-tabbar-on .chatlist { padding-bottom: calc(108px + env(safe-area-inset-bottom, 0px)) !important; }');
    rules.push('body.sg-tabbar-on #column-left .scrollable { padding-bottom: calc(92px + env(safe-area-inset-bottom, 0px)) !important; }');

    // Галочка и плашка создателя @pachadurovtg (косметика SkyGram, видна только в этом моде)
    rules.push('.sg-creator-verified { display: inline-flex !important; align-items: center; justify-content: center; width: 16px; height: 16px; margin-inline-start: 4px; flex: none; vertical-align: -3px; border-radius: 50%; background: linear-gradient(135deg, #7d9bff, #b3c2ff); box-shadow: 0 0 0 1px rgba(255,255,255,.34), 0 3px 10px rgba(74,102,220,.6); pointer-events: none; }');
    rules.push('.sg-creator-verified svg { width: 11px; height: 11px; display: block; }');
    rules.push('.sg-creator-verified--inline { margin-inline-start: 3px; width: 15px; height: 15px; vertical-align: -2px; }');
    rules.push('.sg-creator-pill { display: inline-flex !important; align-items: center; gap: 5px; margin: 7px 0 2px !important; padding: 5px 12px 5px 10px !important; border-radius: 11px !important; background: linear-gradient(135deg, #2b3e96, #4059c4) !important; color: #ffffff !important; font: 700 12px/1.2 -apple-system, BlinkMacSystemFont, "SF Pro Rounded", "Segoe UI", sans-serif !important; letter-spacing: .1px !important; box-shadow: inset 0 0 0 1px rgba(255,255,255,.15), 0 6px 18px rgba(16,26,80,.4) !important; width: max-content !important; max-width: 100% !important; white-space: nowrap !important; pointer-events: none !important; }');
    rules.push('.sg-creator-pill svg { width: 13px; height: 13px; display: block; flex: none; }');
    rules.push('.profile-container.sg-creator-profile .profile-avatars-container { background-image: radial-gradient(circle at 50% 18%, rgba(160,183,255,.30), transparent 58%) !important; }');
    rules.push('.profile-container.sg-creator-profile .profile-name { color: #ffffff !important; text-shadow: 0 2px 14px rgba(20,36,110,.45) !important; }');
    rules.push('.sg-creator-link { color: inherit; }');

    return rules.join('\n');
  }

  function ensureBadge(show) {
    var badge = document.getElementById(BADGE_ID);
    if (!show) {
      if (badge) badge.remove();
      return;
    }
    if (!document.body) return;
    if (!badge) {
      badge = document.createElement('div');
      badge.id = BADGE_ID;
      badge.setAttribute('aria-hidden', 'true');
      badge.textContent = '✦ SkyGram';
      document.body.appendChild(badge);
    } else if (badge.parentNode !== document.body) {
      document.body.appendChild(badge);
    }
  }

  // MARK: - Галочка создателя

  function makeVerified(inline) {
    var el = document.createElement('span');
    el.className = 'sg-creator-verified' + (inline ? ' sg-creator-verified--inline' : '');
    el.setAttribute('title', CREATOR_LABEL);
    el.setAttribute('aria-label', CREATOR_LABEL);
    el.innerHTML = VERIFIED_SVG;
    return el;
  }

  function makePill() {
    var el = document.createElement('span');
    el.className = 'sg-creator-pill';
    el.setAttribute('title', CREATOR_LABEL);
    el.innerHTML = STAR_SVG + '<span>' + CREATOR_LABEL + '</span>';
    return el;
  }

  function isCreatorText(text) {
    if (!text) return false;
    var clean = String(text).replace(/\s+/g, ' ').trim().toLowerCase();
    return clean === CREATOR_USERNAME || clean === '@' + CREATOR_USERNAME;
  }

  function creatorHrefMatch(href) {
    if (!href) return false;
    var h = String(href).toLowerCase();
    return h.indexOf('pachadurovtg') >= 0;
  }

  function linkTargetIsCreator(link) {
    if (!link) return false;
    var raw = (link.getAttribute && (link.getAttribute('href') || '')) || '';
    if (creatorHrefMatch(raw) || creatorHrefMatch(link.href)) return true;
    // В Web K упоминание может быть ссылкой <a class="mention">@username</a> без username в href.
    if (link.tagName === 'A' && link.classList && link.classList.contains('mention')) {
      return isCreatorText(link.textContent || '');
    }
    return false;
  }

  function decorateInlineLinks() {
    var links = document.querySelectorAll('a[href*="pachadurovtg" i], a.mention');
    for (var i = 0; i < links.length; i++) {
      var link = links[i];
      if (!link || !link.parentNode) continue;
      if (!linkTargetIsCreator(link)) continue;
      link.classList.add('sg-creator-link');
      if (link.dataset && link.dataset.sgCreatorBadge === '1') continue;
      // Не трогаем огромные ссылки-обёртки: галочка нужна только у текстовых упоминаний.
      var text = (link.textContent || '').trim();
      if (text.length > 64) continue;
      try {
        link.dataset.sgCreatorBadge = '1';
        link.insertAdjacentElement('afterend', makeVerified(true));
      } catch (e) {}
    }
  }

  function decorateTextMatches() {
    var selectors = '.peer-title, .row-title, .profile-name, .profile-subtitle, [class*="username"]';
    var nodes = document.querySelectorAll(selectors);
    for (var i = 0; i < nodes.length; i++) {
      var el = nodes[i];
      if (!el || !el.parentNode) continue;
      if (el.closest && el.closest('.sg-creator-pill')) continue;
      // Если это сама ссылка на создателя или внутри уже есть ссылка/галочка — не дублируем.
      if (el.matches && el.matches('a[href*="pachadurovtg" i]')) continue;
      if (el.querySelector && el.querySelector('a[href*="pachadurovtg" i], .sg-creator-verified')) continue;
      if (el.dataset && el.dataset.sgCreatorTextBadge === '1') continue;
      var ownText = '';
      for (var j = 0; j < el.childNodes.length; j++) {
        if (el.childNodes[j].nodeType === 3) ownText += el.childNodes[j].nodeValue;
      }
      if (!isCreatorText(ownText)) continue;
      try {
        el.dataset.sgCreatorTextBadge = '1';
        var badge = makeVerified(true);
        badge.classList.add('sg-creator-verified--text');
        el.appendChild(badge);
      } catch (e) {}
    }
  }

  function collectProfileScopes() {
    var scopes = [];
    var WIDE = '.tabs-tab, .sidebar-slider-item, .popup, .popup-container';
    function add(el) {
      if (!el || !el.querySelectorAll) return;
      if (scopes.indexOf(el) < 0) scopes.push(el);
    }
    var roots = document.querySelectorAll('.profile-container, .profile-content, .profile-avatars-info');
    for (var i = 0; i < roots.length; i++) {
      var root = roots[i];
      if (!root) continue;
      var isInfo = root.classList && root.classList.contains('profile-avatars-info');
      // В Web K .profile-container может быть только шапкой профиля, а юзернейм лежит в теле вкладки/попапа.
      // Поэтому для профиля берём самый широкий его контейнер, а не отдельные шапку/тело.
      var wide = root.closest ? root.closest(WIDE) : null;
      if (wide) {
        add(wide);
      } else if (isInfo) {
        add(root.closest ? (root.closest('.profile-container, .profile-content') || root) : root);
      } else {
        add(root);
      }
    }
    return scopes;
  }

  function profileScopeHasCreator(scope) {
    var links = scope.querySelectorAll('a[href*="pachadurovtg" i], a.mention');
    for (var l = 0; l < links.length; l++) {
      if (linkTargetIsCreator(links[l])) return true;
    }
    var texts = scope.querySelectorAll('.profile-name, .profile-subtitle, [class*="username"], .row-title, .row-subtitle, .username');
    for (var t = 0; t < texts.length; t++) {
      if (isCreatorText(texts[t].textContent)) return true;
    }
    return false;
  }

  function decorateProfiles() {
    var scopes = collectProfileScopes();
    for (var i = 0; i < scopes.length; i++) {
      var scope = scopes[i];
      if (!scope) continue;
      var infos = scope.querySelectorAll('.profile-avatars-info');
      var info = infos.length ? infos[0] : (scope.classList && scope.classList.contains('profile-content') ? scope : scope);
      var nameEl = (infos.length ? infos[0].querySelector('.profile-name') : null) || scope.querySelector('.profile-name');
      if (!nameEl && !(scope.classList && (scope.classList.contains('profile-container') || scope.classList.contains('profile-content')))) continue;
      var isCreator = profileScopeHasCreator(scope);
      var containers = scope.querySelectorAll('.profile-container, .profile-content');
      if (!isCreator) {
        if (scope.classList) scope.classList.remove('sg-creator-profile');
        for (var c = 0; c < containers.length; c++) containers[c].classList.remove('sg-creator-profile');
        var stale = scope.querySelectorAll('.sg-creator-pill');
        for (var s = 0; s < stale.length; s++) stale[s].remove();
        continue;
      }
      if (scope.classList) scope.classList.add('sg-creator-profile');
      for (var c2 = 0; c2 < containers.length; c2++) containers[c2].classList.add('sg-creator-profile');
      if (nameEl) {
        if (!nameEl.querySelector('.sg-creator-verified')) {
          nameEl.appendChild(makeVerified(false));
        }
        var infoHost = nameEl.parentNode || info || scope;
        var next = nameEl.nextElementSibling;
        var hasPill = next && next.classList && next.classList.contains('sg-creator-pill');
        if (!hasPill) {
          var allPills = scope.querySelectorAll('.sg-creator-pill');
          for (var p = 0; p < allPills.length; p++) {
            if (allPills[p].parentNode) allPills[p].parentNode.removeChild(allPills[p]);
          }
          try { nameEl.insertAdjacentElement('afterend', makePill()); } catch (e) {}
        }
      }
    }
  }

  function decorateCreator() {
    if (!document.body) return;
    decorateInlineLinks();
    decorateTextMatches();
    decorateProfiles();
  }

  var scheduleDecorator = function () {
    if (creatorTimer) return;
    creatorTimer = setTimeout(function () {
      creatorTimer = null;
      try { decorateCreator(); } catch (e) {}
    }, 160);
  };

  function startCreatorWatcher() {
    if (creatorObserver || !document.body) return;
    try {
      creatorObserver = new MutationObserver(scheduleDecorator);
      creatorObserver.observe(document.body, { childList: true, subtree: true });
    } catch (e) {}
    scheduleDecorator();
  }

  // MARK: - Состояние для нативной панели вкладок

  function isAuthPage() {
    try {
      if (document.body && document.body.classList.contains('has-auth-pages')) return true;
      var auth = document.querySelector('#auth-pages .auth-pages, .auth-pages');
      if (auth && isVisible(auth)) return true;
    } catch (e) {}
    return false;
  }

  function isChatOpen() {
    try {
      if (isAuthPage()) return false;
      var chats = document.querySelectorAll('.chat.active');
      for (var i = 0; i < chats.length; i++) {
        var r = chats[i].getBoundingClientRect();
        if (r.width > 40 && r.height > 40) return true;
      }
    } catch (e) {}
    return false;
  }

  function unreadCount() {
    var total = 0;
    try {
      var badges = document.querySelectorAll('.chatlist-chat .badge.unread');
      for (var i = 0; i < badges.length; i++) {
        var el = badges[i];
        if (!isVisible(el)) continue;
        var txt = (el.textContent || '').replace(/\s+/g, '');
        var n = parseInt(txt, 10);
        if (!isNaN(n)) {
          total += n;
        } else if (el.classList.contains('unread') || !el.classList.contains('is-badge-empty')) {
          total += 1;
        }
      }
    } catch (e) {}
    return Math.min(total, 999);
  }

  function postToNative(payload) {
    try {
      if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.skygram) {
        window.webkit.messageHandlers.skygram.postMessage(payload);
      }
    } catch (e) {}
  }

  function reportState(force) {
    if (!document.body) return;
    var chatOpen = isChatOpen();
    var auth = isAuthPage();
    var unread = unreadCount();
    document.body.classList.toggle('sg-tabbar-on', !chatOpen && !auth);
    var snapshot = (chatOpen ? '1' : '0') + (auth ? '1' : '0') + ':' + unread;
    if (!force && snapshot === lastReportedState) return;
    lastReportedState = snapshot;
    postToNative({ type: 'state', chatOpen: chatOpen, auth: auth, unread: unread, hash: String(location.hash || '') });
  }

  // MARK: - Навигация по вкладкам (через интерфейс Telegram Web K)

  function clickElement(el) {
    if (!el) return false;
    try {
      el.click();
      return true;
    } catch (e) {
      try {
        var ev = new MouseEvent('click', { bubbles: true, cancelable: true, view: window });
        el.dispatchEvent(ev);
        return true;
      } catch (e2) { return false; }
    }
  }

  function visibleMenuToggle() {
    var toggles = document.querySelectorAll('.sidebar-header .btn-menu-toggle, .btn-menu-toggle');
    for (var i = 0; i < toggles.length; i++) {
      if (isVisible(toggles[i])) return toggles[i];
    }
    return null;
  }

  function findMenuItem(pattern) {
    var items = document.querySelectorAll('.btn-menu-item');
    for (var i = 0; i < items.length; i++) {
      var item = items[i];
      if (!isVisible(item)) continue;
      var text = (item.textContent || '').replace(/\s+/g, ' ').trim();
      if (pattern.test(text)) return item;
    }
    return null;
  }

  function visibleBackButton() {
    var backs = document.querySelectorAll('.sidebar-close-button, .sidebar-slider-item.active .sidebar-close-button, .sidebar-header .sidebar-close-button');
    for (var i = 0; i < backs.length; i++) {
      var b = backs[i];
      if (!isVisible(b)) continue;
      if (b.classList.contains('btn-menu-toggle')) continue;
      return b;
    }
    return null;
  }

  function openSearch(retried) {
    var icons = document.querySelectorAll('.sidebar-header .tgico-search, .sidebar-header [class*="search"], #column-left .sidebar-header .tgico-search');
    for (var i = 0; i < icons.length; i++) {
      var icon = icons[i];
      if (!isVisible(icon)) continue;
      var target = icon.closest ? (icon.closest('button, a, .btn-icon') || icon) : icon;
      if (clickElement(target)) return true;
    }
    var inputs = document.querySelectorAll('.input-search-input, #column-left input[type="text"], #column-left input[type="search"]');
    for (var j = 0; j < inputs.length; j++) {
      var input = inputs[j];
      if (!isVisible(input)) continue;
      try {
        input.focus();
        clickElement(input);
        return true;
      } catch (e) {}
    }
    // Открыта вторичная вкладка (настройки/звонки/контакты) — возвращаемся к чатам и пробуем ещё раз.
    if (!retried) {
      var back = visibleBackButton();
      if (back) {
        clickElement(back);
        setTimeout(function () { try { openSearch(true); } catch (e) {} }, 450);
        return true;
      }
    }
    return false;
  }

  function hasVisibleChatList() {
    try {
      var list = document.querySelector('.chatlist');
      if (list && isVisible(list)) return true;
      var items = document.querySelectorAll('.chatlist-chat');
      for (var i = 0; i < items.length; i++) {
        if (isVisible(items[i])) return true;
      }
    } catch (e) {}
    return false;
  }

  function openChats() {
    // Если список чатов уже на экране — ничего не делаем.
    if (!isChatOpen() && hasVisibleChatList()) return true;
    var hash = String(location.hash || '');
    if (!hash) {
      // Открыта вторичная вкладка «Настройки»/«Звонки»/«Контакты» — у неё в шапке есть кнопка «назад».
      var back = visibleBackButton();
      if (back) {
        clickElement(back);
        return true;
      }
    }
    // Надёжный возврат к списку чатов: корень Web K без хеша, а если адрес уже корневой — перезагрузка.
    try {
      var rootURL = location.origin + location.pathname;
      if (location.href === rootURL) {
        location.reload();
      } else {
        location.href = rootURL;
      }
    } catch (e) {}
    return true;
  }

  function openWebKSection(section, retried) {
    var patterns = {
      calls: /(calls|звонк|дзвінк|қоңырау|appels?|chiamate|llamadas)/i,
      contacts: /(contacts|контакт|байланыс|contactos|contatti)/i,
      settings: /(settings|настройк|налаштув|параметр|impostazioni|configuraci|einstellungen)/i
    };
    var pattern = patterns[section];
    if (!pattern) return false;
    // Если меню уже открыто — просто кликаем пункт.
    var existing = findMenuItem(pattern);
    if (existing) {
      clickElement(existing);
      return true;
    }
    var toggle = visibleMenuToggle();
    if (!toggle) {
      // Открыта вторичная вкладка (например, «Звонки») — сначала возвращаемся к списку чатов,
      // где в шапке есть кнопка меню, и пробуем ещё раз.
      if (!retried) {
        var back = visibleBackButton();
        if (back) {
          clickElement(back);
          setTimeout(function () { try { openWebKSection(section, true); } catch (e) {} }, 500);
          return true;
        }
      }
      return false;
    }
    clickElement(toggle);
    var attempts = 0;
    var timer = setInterval(function () {
      attempts += 1;
      var item = findMenuItem(pattern);
      if (item) {
        clearInterval(timer);
        clickElement(item);
      } else if (attempts > 22) {
        clearInterval(timer);
      }
    }, 90);
    return true;
  }

  function openSection(section) {
    try {
      if (section === 'search') return openSearch();
      if (section === 'chats') return openChats();
      if (section === 'calls' || section === 'contacts' || section === 'settings') return openWebKSection(section);
    } catch (e) {}
    return false;
  }

  function ensure(force) {
    if (!current) return;
    var style = document.getElementById(STYLE_ID);
    if (!style) {
      style = document.createElement('style');
      style.id = STYLE_ID;
      (document.head || document.documentElement).appendChild(style);
    }
    var css = current._css;
    if (style.textContent !== css) style.textContent = css;
    ensureBadge(!!current.badge);
    if (document.title !== 'SkyGram') {
      try { document.title = 'SkyGram'; } catch (e) {}
    }
    startCreatorWatcher();
    if (force === true) scheduleDecorator();
  }

  function apply(cfg) {
    current = normalize(cfg || {});
    current._css = buildCss(current);
    ensure(true);
    scheduleDecorator();
    setTimeout(function () { reportState(true); }, 120);
    return true;
  }

  window.SkyGram = {
    version: VERSION,
    installed: true,
    creator: CREATOR_USERNAME,
    apply: apply,
    refresh: function () { ensure(false); },
    openSection: openSection,
    isChatOpen: isChatOpen,
    decorateCreator: decorateCreator
  };

  // Наблюдение за состоянием вкладок и периодическая проверка (Telegram — SPA).
  try {
    setInterval(function () {
      try { ensure(false); } catch (e) {}
      try { reportState(false); } catch (e) {}
    }, 650);
    window.addEventListener('hashchange', function () { setTimeout(function () { reportState(true); }, 80); });
    window.addEventListener('popstate', function () { setTimeout(function () { reportState(true); }, 80); });
    window.addEventListener('resize', function () { lastReportedState = ''; });
    document.addEventListener('click', function () { setTimeout(function () { reportState(true); }, 250); }, true);
    document.addEventListener('visibilitychange', function () { if (!document.hidden) reportState(true); });
  } catch (e) {}
})();
