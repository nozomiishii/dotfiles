// ==UserScript==
// @name         X Quick Mute
// @namespace    nozomiishii
// @version      0.1.0
// @author       Nozomi Ishii
// @description  Add a quick mute button to X timeline posts that also sends Not interested feedback
// @license      MIT
// @icon         https://www.google.com/s2/favicons?sz=64&domain=x.com
// @homepage     https://github.com/nozomiishii/dotfiles#readme
// @homepageURL  https://github.com/nozomiishii/dotfiles#readme
// @source       https://github.com/nozomiishii/dotfiles.git
// @supportURL   https://github.com/nozomiishii/dotfiles/issues
// @downloadURL  https://raw.githubusercontent.com/nozomiishii/dotfiles/main/home/.config/tampermonkey/x-mute.user.js
// @updateURL    https://raw.githubusercontent.com/nozomiishii/dotfiles/main/home/.config/tampermonkey/x-mute.user.js
// @match        https://x.com/*
// @match        https://twitter.com/*
// @grant        none
// ==/UserScript==

(function () {
  "use strict";
  var TWEET_SELECTOR = 'article[data-testid="tweet"]';
  var AVATAR_SELECTOR = '[data-testid="Tweet-User-Avatar"]';
  var ACTION_GROUP_SELECTOR = '[role="group"]';
  var CARET_SELECTOR = '[data-testid="caret"]';
  var MENU_ITEM_SELECTOR = '[role="menuitem"]';
  var MENU_CONTAINER_SELECTOR =
    '[role="menu"], [data-testid="Dropdown"], [data-testid="sheetDialog"]';
  var BUTTON_ATTR = "data-x-quick-mute-button";
  var BUTTON_SELECTOR = "[data-x-quick-mute-button]";
  var STYLE_ID = "x-quick-mute-style";
  var STYLE_SELECTOR = "#x-quick-mute-style";
  var HIDE_MENU_CLASS = "x-quick-mute-hiding-menu";
  var MENU_WAIT_TIMEOUT_MS = 1500;
  var MENU_CLOSE_DELAY_MS = 120;
  var MUTE_TEXT_PATTERNS = [/^(?:@\S+さんを)?ミュート$/u, /^mute(?:\s+@\S+)?$/iu];
  var NOT_INTERESTED_PATTERNS = [
    /この(?:ポスト|ツイート)に興味がない/u,
    /not interested in this (?:post|tweet)/iu,
  ];
  var CANCEL_TEXT_PATTERNS = [/^キャンセル$/u, /^cancel$/iu];
  var SVG_NS = "http://www.w3.org/2000/svg";
  var MUTE_ICON_PATH =
    "M18 6.59V1.2L8.71 7H5.5C4.12 7 3 8.12 3 9.5v5C3 15.88 4.12 17 5.5 17h2.09l-2.3 2.29 1.42 1.42 15.5-15.5-1.42-1.42L18 6.59zm-8 8V8.55l6-3.75v3.79l-6 6zM5 9.5c0-.28.22-.5.5-.5H8v6H5.5c-.28 0-.5-.22-.5-.5v-5zm6.5 9.24l1.45-1.45L16 19.2V14l2 .02v8.78l-6.5-4.06z";
  var injectStyles = () => {
    if (document.querySelector(STYLE_SELECTOR)) return;
    const style = document.createElement("style");
    style.id = STYLE_ID;
    style.textContent = `
    .x-quick-mute-slot {
      margin-top: auto;
      display: flex;
      justify-content: center;
      width: 100%;
      padding-bottom: 2px;
    }

    .x-quick-mute-btn {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      width: 34px;
      height: 34px;
      padding: 0;
      border: 0;
      border-radius: 9999px;
      background: transparent;
      color: rgb(113, 118, 123);
      cursor: pointer;
      touch-action: manipulation;
      transition: background-color 0.2s ease, color 0.2s ease;
    }

    .x-quick-mute-btn:hover,
    .x-quick-mute-btn:active {
      background-color: rgba(244, 33, 46, 0.1);
      color: rgb(244, 33, 46);
    }

    .x-quick-mute-btn:disabled {
      opacity: 0.4;
      pointer-events: none;
    }

    html.${HIDE_MENU_CLASS} #layers [role="menu"],
    html.${HIDE_MENU_CLASS} #layers [data-testid="Dropdown"],
    html.${HIDE_MENU_CLASS} #layers [data-testid="sheetDialog"],
    html.${HIDE_MENU_CLASS} #layers [data-testid="mask"] {
      opacity: 0 !important;
      pointer-events: none !important;
    }
  `;
    document.head.append(style);
  };
  var normalizeMenuText = (element) => element.textContent.replaceAll(/\s+/gu, " ").trim();
  var hasMatchingPattern = (text, patterns) => patterns.some((pattern) => pattern.test(text));
  var createMuteIcon = () => {
    const svg = document.createElementNS(SVG_NS, "svg");
    const path = document.createElementNS(SVG_NS, "path");
    svg.setAttribute("viewBox", "0 0 24 24");
    svg.setAttribute("width", "18");
    svg.setAttribute("height", "18");
    svg.setAttribute("aria-hidden", "true");
    svg.style.fill = "currentColor";
    path.setAttribute("d", MUTE_ICON_PATH);
    svg.append(path);
    return svg;
  };
  var sleep = async (ms) =>
    new Promise((resolve) => {
      globalThis.setTimeout(resolve, ms);
    });
  var getOpenMenuItems = () =>
    [...document.querySelectorAll(MENU_ITEM_SELECTOR)].filter((item) => item.isConnected);
  var waitForMenuItems = async (timeoutMs) => {
    const existing = getOpenMenuItems();
    if (existing.length > 0) return existing;
    return new Promise((resolve) => {
      const observer = new MutationObserver(() => {
        const items = getOpenMenuItems();
        if (items.length === 0) return;
        cleanup();
        resolve(items);
      });
      const timer = globalThis.setTimeout(() => {
        cleanup();
        resolve([]);
      }, timeoutMs);
      const cleanup = () => {
        observer.disconnect();
        globalThis.clearTimeout(timer);
      };
      observer.observe(document.body, {
        childList: true,
        subtree: true,
      });
    });
  };
  var readReactOnClick = (element) => {
    const propsKey = Object.keys(element).find((key) => key.startsWith("__reactProps$"));
    if (!propsKey) return;
    const reactProps = Reflect.get(element, propsKey);
    if (typeof reactProps !== "object" || reactProps === null) return;
    const handler = Reflect.get(reactProps, "onClick");
    if (typeof handler !== "function") return;
    return handler;
  };
  var findReactClickHandler = (item) => {
    const candidates = [item, ...item.querySelectorAll("*")];
    let ancestor = item.parentElement;
    while (ancestor && !ancestor.matches(MENU_CONTAINER_SELECTOR)) {
      candidates.push(ancestor);
      ancestor = ancestor.parentElement;
    }
    for (const candidate of candidates) {
      const handler = readReactOnClick(candidate);
      if (handler)
        return {
          handler,
          target: candidate,
        };
    }
  };
  var createSyntheticClickEvent = (target) => ({
    bubbles: true,
    cancelable: true,
    currentTarget: target,
    defaultPrevented: false,
    isDefaultPrevented: () => false,
    isPropagationStopped: () => false,
    nativeEvent: new MouseEvent("click", {
      bubbles: true,
      cancelable: true,
    }),
    persist: () => {},
    preventDefault: () => {},
    stopPropagation: () => {},
    target,
    type: "click",
  });
  var closeOpenMenu = () => {
    const cancelButton = [
      ...document.querySelectorAll('#layers button, #layers [role="button"]'),
    ].find((button) => hasMatchingPattern(normalizeMenuText(button), CANCEL_TEXT_PATTERNS));
    if (cancelButton) {
      cancelButton.click();
      return;
    }
    const mask = document.querySelector('#layers [data-testid="mask"]');
    if (mask) {
      mask.click();
      return;
    }
    document.dispatchEvent(
      new KeyboardEvent("keydown", {
        bubbles: true,
        key: "Escape",
      }),
    );
  };
  var muteAndMarkNotInterested = async (tweet, button, state) => {
    if (state.isProcessing) return;
    const caret = tweet.querySelector(CARET_SELECTOR);
    if (!caret) return;
    state.isProcessing = true;
    button.disabled = true;
    document.documentElement.classList.add(HIDE_MENU_CLASS);
    try {
      caret.click();
      const menuItems = await waitForMenuItems(MENU_WAIT_TIMEOUT_MS);
      const muteItem = menuItems.find((item) =>
        hasMatchingPattern(normalizeMenuText(item), MUTE_TEXT_PATTERNS),
      );
      if (!muteItem) {
        closeOpenMenu();
        return;
      }
      const notInterestedItem = menuItems.find((item) =>
        hasMatchingPattern(normalizeMenuText(item), NOT_INTERESTED_PATTERNS),
      );
      const capturedNotInterested = notInterestedItem
        ? findReactClickHandler(notInterestedItem)
        : void 0;
      muteItem.click();
      if (notInterestedItem) {
        if (notInterestedItem.isConnected) notInterestedItem.click();
        else if (capturedNotInterested)
          try {
            capturedNotInterested.handler(createSyntheticClickEvent(capturedNotInterested.target));
          } catch {}
      }
      await sleep(MENU_CLOSE_DELAY_MS);
    } finally {
      document.documentElement.classList.remove(HIDE_MENU_CLASS);
      button.disabled = false;
      state.isProcessing = false;
    }
  };
  var findAvatarColumn = (tweet) => {
    const avatar = tweet.querySelector(AVATAR_SELECTOR);
    if (!avatar) return;
    let current = avatar;
    while (current && current !== tweet) {
      if (current.nextElementSibling?.querySelector(ACTION_GROUP_SELECTOR)) return current;
      current = current.parentElement;
    }
  };
  var injectMuteButton = (tweet, state) => {
    if (tweet.querySelector(BUTTON_SELECTOR)) return;
    if (!tweet.querySelector(CARET_SELECTOR)) return;
    const avatarColumn = findAvatarColumn(tweet);
    if (!avatarColumn) return;
    const slot = document.createElement("div");
    const button = document.createElement("button");
    slot.className = "x-quick-mute-slot";
    button.type = "button";
    button.className = "x-quick-mute-btn";
    button.setAttribute(BUTTON_ATTR, "true");
    button.setAttribute("aria-label", "ミュートしてこのポストに興味がないを送信");
    button.title = "ミュート + このポストに興味がない";
    button.append(createMuteIcon());
    button.addEventListener("click", (event) => {
      event.preventDefault();
      event.stopPropagation();
      muteAndMarkNotInterested(tweet, button, state);
    });
    slot.append(button);
    avatarColumn.append(slot);
  };
  var scanTweets = (state) => {
    for (const tweet of document.querySelectorAll(TWEET_SELECTOR)) injectMuteButton(tweet, state);
  };
  var init = () => {
    const state = {
      isProcessing: false,
      isScanQueued: false,
    };
    const scheduleScan = () => {
      if (state.isScanQueued) return;
      state.isScanQueued = true;
      globalThis.requestAnimationFrame(() => {
        state.isScanQueued = false;
        scanTweets(state);
      });
    };
    injectStyles();
    scanTweets(state);
    new MutationObserver(() => {
      scheduleScan();
    }).observe(document.body, {
      childList: true,
      subtree: true,
    });
  };
  init();
})();
