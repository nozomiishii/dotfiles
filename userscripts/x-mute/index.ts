const TWEET_SELECTOR = 'article[data-testid="tweet"]';
const AVATAR_SELECTOR = '[data-testid="Tweet-User-Avatar"]';
const ACTION_GROUP_SELECTOR = '[role="group"]';
const CARET_SELECTOR = '[data-testid="caret"]';
const MENU_ITEM_SELECTOR = '[role="menuitem"]';
const MENU_CONTAINER_SELECTOR =
  '[role="menu"], [data-testid="Dropdown"], [data-testid="sheetDialog"]';

const BUTTON_ATTR = "data-x-quick-mute-button";
const BUTTON_SELECTOR = "[data-x-quick-mute-button]";
const STYLE_ID = "x-quick-mute-style";
const STYLE_SELECTOR = "#x-quick-mute-style";
const HIDE_MENU_CLASS = "x-quick-mute-hiding-menu";
const MENU_WAIT_TIMEOUT_MS = 1500;
const MENU_CLOSE_DELAY_MS = 120;

const MUTE_TEXT_PATTERNS = [/^(?:@\S+さんを)?ミュート$/u, /^mute(?:\s+@\S+)?$/iu];
const NOT_INTERESTED_PATTERNS = [
  /この(?:ポスト|ツイート)に興味がない/u,
  /not interested in this (?:post|tweet)/iu,
];
const CANCEL_TEXT_PATTERNS = [/^キャンセル$/u, /^cancel$/iu];

const SVG_NS = "http://www.w3.org/2000/svg";
// X のミュートアイコン（斜線付きスピーカー）
const MUTE_ICON_PATH =
  "M18 6.59V1.2L8.71 7H5.5C4.12 7 3 8.12 3 9.5v5C3 15.88 4.12 17 5.5 17h2.09l-2.3 2.29 1.42 1.42 15.5-15.5-1.42-1.42L18 6.59zm-8 8V8.55l6-3.75v3.79l-6 6zM5 9.5c0-.28.22-.5.5-.5H8v6H5.5c-.28 0-.5-.22-.5-.5v-5zm6.5 9.24l1.45-1.45L16 19.2V14l2 .02v8.78l-6.5-4.06z";

interface CapturedClickHandler {
  handler: ReactClickHandler;
  target: HTMLElement;
}

type ReactClickHandler = (event: ReactSyntheticClickEvent) => void;

interface ReactSyntheticClickEvent {
  bubbles: boolean;
  cancelable: boolean;
  currentTarget: HTMLElement;
  defaultPrevented: boolean;
  isDefaultPrevented: () => boolean;
  isPropagationStopped: () => boolean;
  nativeEvent: MouseEvent;
  persist: () => void;
  preventDefault: () => void;
  stopPropagation: () => void;
  target: HTMLElement;
  type: "click";
}

interface RuntimeState {
  isProcessing: boolean;
  isScanQueued: boolean;
}

const injectStyles = (): void => {
  if (document.querySelector(STYLE_SELECTOR)) {
    return;
  }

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

const normalizeMenuText = (element: Element): string =>
  element.textContent.replaceAll(/\s+/gu, " ").trim();

const hasMatchingPattern = (text: string, patterns: readonly RegExp[]): boolean =>
  patterns.some((pattern) => pattern.test(text));

const createMuteIcon = (): SVGSVGElement => {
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

const sleep = async (ms: number): Promise<void> =>
  new Promise((resolve) => {
    globalThis.setTimeout(resolve, ms);
  });

const getOpenMenuItems = (): HTMLElement[] =>
  [...document.querySelectorAll<HTMLElement>(MENU_ITEM_SELECTOR)].filter(
    (item) => item.isConnected,
  );

const waitForMenuItems = async (timeoutMs: number): Promise<HTMLElement[]> => {
  const existing = getOpenMenuItems();

  if (existing.length > 0) {
    return existing;
  }

  return new Promise((resolve) => {
    const observer = new MutationObserver(() => {
      const items = getOpenMenuItems();

      if (items.length === 0) {
        return;
      }

      cleanup();
      resolve(items);
    });

    const timer = globalThis.setTimeout(() => {
      cleanup();
      resolve([]);
    }, timeoutMs);

    const cleanup = (): void => {
      observer.disconnect();
      globalThis.clearTimeout(timer);
    };

    observer.observe(document.body, { childList: true, subtree: true });
  });
};

const readReactOnClick = (element: Element): ReactClickHandler | undefined => {
  const propsKey = Object.keys(element).find((key) => key.startsWith("__reactProps$"));

  if (!propsKey) {
    return undefined;
  }

  const reactProps: unknown = Reflect.get(element, propsKey);

  if (typeof reactProps !== "object" || reactProps === null) {
    return undefined;
  }

  const handler: unknown = Reflect.get(reactProps, "onClick");

  if (typeof handler !== "function") {
    return undefined;
  }

  return handler as ReactClickHandler;
};

const findReactClickHandler = (item: HTMLElement): CapturedClickHandler | undefined => {
  // X は react-native-web を使っており、onClick が menuitem 本体または内側・外側のラッパーに付く
  const candidates: HTMLElement[] = [item, ...item.querySelectorAll<HTMLElement>("*")];

  let ancestor = item.parentElement;

  while (ancestor && !ancestor.matches(MENU_CONTAINER_SELECTOR)) {
    candidates.push(ancestor);
    ancestor = ancestor.parentElement;
  }

  for (const candidate of candidates) {
    const handler = readReactOnClick(candidate);

    if (handler) {
      return { handler, target: candidate };
    }
  }

  return undefined;
};

const createSyntheticClickEvent = (target: HTMLElement): ReactSyntheticClickEvent => ({
  bubbles: true,
  cancelable: true,
  currentTarget: target,
  defaultPrevented: false,
  isDefaultPrevented: () => false,
  isPropagationStopped: () => false,
  nativeEvent: new MouseEvent("click", { bubbles: true, cancelable: true }),
  persist: () => {
    // React の SyntheticEvent 互換のため空関数を用意する
  },
  preventDefault: () => {
    // React の SyntheticEvent 互換のため空関数を用意する
  },
  stopPropagation: () => {
    // React の SyntheticEvent 互換のため空関数を用意する
  },
  target,
  type: "click",
});

const closeOpenMenu = (): void => {
  const cancelButton = [
    ...document.querySelectorAll<HTMLElement>('#layers button, #layers [role="button"]'),
  ].find((button) => hasMatchingPattern(normalizeMenuText(button), CANCEL_TEXT_PATTERNS));

  if (cancelButton) {
    cancelButton.click();

    return;
  }

  const mask = document.querySelector<HTMLElement>('#layers [data-testid="mask"]');

  if (mask) {
    mask.click();

    return;
  }

  document.dispatchEvent(new KeyboardEvent("keydown", { bubbles: true, key: "Escape" }));
};

const muteAndMarkNotInterested = async (
  tweet: HTMLElement,
  button: HTMLButtonElement,
  state: RuntimeState,
): Promise<void> => {
  if (state.isProcessing) {
    return;
  }

  const caret = tweet.querySelector<HTMLElement>(CARET_SELECTOR);

  if (!caret) {
    return;
  }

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

    // 片方を押すとメニューとツイートが即座に閉じるため、押下前に「興味がない」の React ハンドラを控えておく
    const capturedNotInterested = notInterestedItem
      ? findReactClickHandler(notInterestedItem)
      : undefined;

    muteItem.click();

    if (notInterestedItem) {
      if (notInterestedItem.isConnected) {
        notInterestedItem.click();
      } else if (capturedNotInterested) {
        try {
          capturedNotInterested.handler(createSyntheticClickEvent(capturedNotInterested.target));
        } catch {
          // ミュート本体は完了済みのため、補助アクションの失敗で全体を止めない
        }
      }
    }

    await sleep(MENU_CLOSE_DELAY_MS);
  } finally {
    document.documentElement.classList.remove(HIDE_MENU_CLASS);
    button.disabled = false;
    state.isProcessing = false;
  }
};

const findAvatarColumn = (tweet: HTMLElement): HTMLElement | undefined => {
  const avatar = tweet.querySelector<HTMLElement>(AVATAR_SELECTOR);

  if (!avatar) {
    return undefined;
  }

  let current: HTMLElement | null = avatar;

  while (current && current !== tweet) {
    const sibling = current.nextElementSibling;

    // 右側のカラムにアクションバーがある 2 カラム構成（タイムラインの投稿）だけを対象にする
    if (sibling?.querySelector(ACTION_GROUP_SELECTOR)) {
      return current;
    }

    current = current.parentElement;
  }

  return undefined;
};

const injectMuteButton = (tweet: HTMLElement, state: RuntimeState): void => {
  if (tweet.querySelector(BUTTON_SELECTOR)) {
    return;
  }

  if (!tweet.querySelector(CARET_SELECTOR)) {
    return;
  }

  const avatarColumn = findAvatarColumn(tweet);

  if (!avatarColumn) {
    return;
  }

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
    void muteAndMarkNotInterested(tweet, button, state);
  });

  slot.append(button);
  avatarColumn.append(slot);
};

const scanTweets = (state: RuntimeState): void => {
  for (const tweet of document.querySelectorAll<HTMLElement>(TWEET_SELECTOR)) {
    injectMuteButton(tweet, state);
  }
};

const init = (): void => {
  const state: RuntimeState = {
    isProcessing: false,
    isScanQueued: false,
  };

  const scheduleScan = (): void => {
    if (state.isScanQueued) {
      return;
    }

    state.isScanQueued = true;
    globalThis.requestAnimationFrame(() => {
      state.isScanQueued = false;
      scanTweets(state);
    });
  };

  injectStyles();
  scanTweets(state);

  const observer = new MutationObserver(() => {
    scheduleScan();
  });

  observer.observe(document.body, { childList: true, subtree: true });
};

init();
