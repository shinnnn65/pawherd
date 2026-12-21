/* PawHerd Official Website — Trilingual i18n, SFX, Release Sync & UI Wiring */
(() => {
  const FALLBACK_VERSION = "v1.3.2";
  const FALLBACK_DATE = "2026-12-19";
  const FALLBACK_DMG = "https://github.com/shinnnn65/pawherd/releases/download/v1.3.2/PawHerd-1.3.2-macos.dmg";
  const RELEASES_API = "https://api.github.com/repos/shinnnn65/pawherd/releases/latest";

  const WEATHERS = ["clear", "rain", "wind", "snow"];
  const WEATHER_ICONS = { clear: "☀️", rain: "🌧️", wind: "🍃", snow: "❄️" };

  const PET_CATALOG = [
    { id: "notes", name: "Notes", cw: 46, ch: 48, quips: { zh: ["记得记下灵感", "清单已打勾 ✓", "今天也要记录"], en: ["Jot that down!", "Checklist ready ✓", "Nice idea"], ja: ["メモしたよ！", "チェック完了 ✓", "いいアイデア"] } },
    { id: "wechat", name: "WeChat", cw: 42, ch: 48, quips: { zh: ["收到啦～", "滴滴！新消息", "摸鱼休息一下"], en: ["Got it!", "Ping! New message", "Quick break?"], ja: ["了解〜", "ピコン！新着", "ひと休みしよ"] } },
    { id: "weather", name: "Weather", cw: 42, ch: 48, quips: { zh: ["今天适合晒太阳", "要带小雨伞吗？", "抬头看看云"], en: ["Great day for sun!", "Bring an umbrella?", "Look at the clouds"], ja: ["お散歩日和！", "傘がいるかな？", "雲を見上げよう"] } },
    { id: "claude", name: "Claude", cw: 47, ch: 51, quips: { zh: ["让我陪你想想…", "今天也要开心呀", "晒会儿太阳～"], en: ["Let me think with you…", "Have a cozy day!", "Chilling in the sun~"], ja: ["いっしょに考えよ…", "いい一日になりますように", "ひなたぼっこ中〜"] } },
    // Extra playground visitors (summoned via cabin [!], not all spoiled in grid)
    { id: "chrome", name: "Chrome", cw: 42, ch: 48, quips: { zh: ["又开了新标签页", "冲浪中～", "查完就关掉"], en: ["Another new tab!", "Web surfing~", "Just checking"], ja: ["またタブ増えた！", "ネットサーフィン", "調べもの中"] } },
    { id: "figma", name: "Figma", cw: 32, ch: 48, quips: { zh: ["对齐像素！", "再往左 1px", "画布真整洁"], en: ["Align those pixels!", "1px to the left", "Tidy canvas"], ja: ["1px 左へ！", "ピクセル揃えよう", "きれいなキャンバス"] } },
  ];

  // 4 mystery silhouette teasers shown in the grid (never spoil identity)
  const MYSTERY_SLOTS = [
    { id: "obsidian", cw: 42, ch: 48 },
    { id: "safari", cw: 30, ch: 48 },
    { id: "figma", cw: 32, ch: 48 },
    { id: "antigravity", cw: 42, ch: 48 },
  ];

  const MEDALS = [
    { file: "medal_first_encounter.png", zh: "初次偶遇", en: "First Encounter", ja: "はじめての出会い" },
    { file: "medal_ai_squad.png", zh: "AI 小队", en: "AI Squad", ja: "AI スクワッド" },
    { file: "medal_lively_desktop.png", zh: "热闹桌面", en: "Lively Desktop", ja: "にぎやかデスク" },
    { file: "medal_growing_strong.png", zh: "茁壮成长", en: "Growing Strong", ja: "すくすく成長" },
    { file: "medal_desktop_elder.png", zh: "桌面元老", en: "Desktop Elder", ja: "デスクの先輩" },
    { file: "medal_pb_combo_master.png", zh: "连击大师", en: "Combo Master", ja: "コンボマスター" },
    { file: "medal_pb_clutch_revive.png", zh: "绝境复活", en: "Clutch Revive", ja: "奇跡の復活" },
    { file: "medal_hs_eagle_eye.png", zh: "火眼金睛", en: "Eagle Eye", ja: "イーグルアイ" },
    { file: "medal_hs_grade_s.png", zh: "S 级寻宠", en: "Grade S Finder", ja: "S ランク発見" },
    { file: "medal_category_collector.png", zh: "全能收集", en: "Category Collector", ja: "コレクター" },
  ];

  const GAMES = {
    pinball: {
      gif: "assets/demos/pet-pinball.gif",
      badge: "PINBALL",
      alt: "Pet Pinball gameplay demo",
      controls: {
        zh: ["鼠标移动蹦床", "全员护航 / 最后团子", "高连击复活伙伴"],
        en: ["Mouse moves trampoline", "All-Hands / Last Paw", "Combo revives pets"],
        ja: ["マウスで操作", "全員キープ / 最後の1匹", "コンボで復活"],
      },
      medals: [5, 6],
    },
    slingshot: {
      gif: "assets/demos/slingshot-defense.gif",
      badge: "SLINGSHOT",
      alt: "Slingshot Defense gameplay demo",
      controls: {
        zh: ["拖拽屋顶弹弓", "松手发射守零食", "Option+单击发动特技"],
        en: ["Pull rooftop slingshot", "Release to defend snacks", "Option-click special"],
        ja: ["屋上のパチンコを引く", "離しておやつを防衛", "Option+クリック特技"],
      },
      medals: [0, 3],
    },
    hide: {
      gif: "assets/demos/window-hide-and-seek.gif",
      badge: "HIDE & SEEK",
      alt: "Window Hide and Seek gameplay demo",
      controls: {
        zh: ["限时 20 秒寻宠", "可拖开桌面窗口", "连胜冲刺 S 级"],
        en: ["20s to find pets", "Drag real windows aside", "Streak for Grade S"],
        ja: ["制限時間 20 秒", "ウィンドウを動かす", "連勝で S ランク"],
      },
      medals: [7, 8],
    },
    laser: {
      gif: "assets/demos/laser-pointer.gif",
      badge: "LASER TOY",
      alt: "Laser Pointer gameplay demo",
      controls: {
        zh: ["滑动鼠标引导红点", "沿窗边直爬或包抄", "双宠竞速追逐"],
        en: ["Sweep the red dot", "Climb edges or flank", "Two-pet chase"],
        ja: ["赤い点を動かす", "登ったり回り込んだり", "2 匹で追いかけっこ"],
      },
      medals: [2, 9],
    },
  };

  const I18N = {
    zh: {
      "doc.title": "PawHerd — 把常用 Mac 应用养成像素桌宠",
      "nav.skip": "跳到正文",
      "nav.toybox": "玩具箱",
      "nav.companions": "伙伴偶遇",
      "nav.cabin": "小屋与勋章",
      "nav.install": "隐私与安装",
      "nav.themeAria": "切换昼夜模式",
      "nav.sfxAria": "开关像素音效",
      "nav.download": "下载",
      "hero.pill": "免费 · MIT 开源",
      "hero.title": "把常用的 Mac 应用，养成桌上的像素伙伴",
      "hero.subtitle": "它们会沿着窗口攀爬、互相叠罗汉、追着红点跑。轻量省电，纯本地运行，安静陪你度过每天的桌面时光。",
      "hero.downloadBtn": "下载 Mac 版 (.dmg)",
      "hero.githubBtn": "GitHub 源码",
      "hero.meta": "Apple 芯片 · macOS 13 Ventura+ · 免费开源 · 无遥测",
      "hero.scrollCue": "向下探索 ↓",
      "finale.backTop": "回到顶部 ↑",
      "rail.s0": "桌面",
      "rail.s1": "玩具箱",
      "rail.s2": "偶遇",
      "rail.s3": "小屋",
      "rail.s4": "安心",
      "rail.s5": "下载",
      "stage.discovered": "已偶遇",
      "stage.laser": "激光笔",
      "stage.summon": "偶遇伙伴",
      "stage.canvasAria": "PawHerd 互动桌面演示区",
      "stage.cabinAria": "点击小木屋偶遇新伙伴",
      "stage.teaser": "更多神秘伙伴，下载后等你亲自偶遇 ✨",
      "stage.hint1": "点击摸头聊天",
      "stage.hint2": "拖拽拎起掉落",
      "stage.hint3": "点小木屋 [!] 收养新伙伴",
      "stage.hint4": "开激光笔遛宠",
      "weather.clear": "晴天",
      "weather.rain": "雨天",
      "weather.wind": "落叶",
      "weather.snow": "下雪",
      "toybox.kicker": "TOYBOX",
      "toybox.title": "打开玩具箱，桌面窗口就是游戏场地",
      "toybox.desc": "右键点击小木屋即可开始 4 款桌面小游戏，战绩与连击自动记入「游戏」页与勋章墙。",
      "toybox.medalsLabel": "关联勋章",
      "games.pinball.tab": "团子弹珠台",
      "games.pinball.title": "团子弹珠台",
      "games.pinball.desc": "移动鼠标控制像素蹦床，接住从桌面窗口弹回来的宠物。「全员护航」漏接一只就结束，「最后团子」可以靠高连击复活伙伴。",
      "games.slingshot.tab": "弹弓守卫",
      "games.slingshot.title": "弹弓守卫",
      "games.slingshot.desc": "拉开屋顶的弹弓，松手发射宠物守住三份零食。飞行中按住 Option 单击，还能发动空中特技击退捣蛋怪。",
      "games.hide.tab": "窗口捉迷藏",
      "games.hide.title": "窗口捉迷藏",
      "games.hide.desc": "20 秒内找出躲在桌面窗口与像素草丛后的伙伴。拖开窗口，躲在后面的那只可能一溜烟跑去别处。",
      "games.laser.tab": "红点激光笔",
      "games.laser.title": "红点激光笔",
      "games.laser.desc": "沿着窗口边缘移动红点，看两只宠物如何配合追逐——有的直接向上攀爬，有的会绕过窗角包抄。",
      "dex.kicker": "COMPANIONS",
      "dex.title": "谁会敲开你的小木屋？",
      "dex.desc": "先剧透几位小伙伴——更多隐藏形象留给你在桌面慢慢偶遇，新伙伴也还在持续扩充中。",
      "dex.summon": "放进上方桌面",
      "dex.toastSummon": "已放进上方桌面玩耍！",
      "dex.mysteryName": "???",
      "dex.mysteryChip": "待偶遇 · 持续扩充中",
      "dex.mysteryHints": [
        "藏在某个你每天都会打开的软件里…",
        "更多隐藏伙伴，下载后慢慢偶遇 ✨",
        "新伙伴还在陆续搬进小木屋～",
        "嘘——留点神秘感，等你亲眼遇见",
      ],
      "growth.s1Title": "正常使用你的 Mac",
      "growth.s1Desc": "安静感知常用应用的活跃节奏，不需要屏幕录制或辅助功能权限。",
      "growth.s2Title": "小木屋冒出 [!]",
      "growth.s2Desc": "点开感叹号遇见新伙伴，慢慢节奏偶遇，喜欢再收养进名册。",
      "growth.s3Title": "活跃即成长，永不掉级",
      "growth.s3Desc": "陪伴天数自然升级；就算休假一周，你的伙伴也永远安稳留在原地。",
      "cabin.kicker": "CABIN & MEDALS",
      "cabin.title": "会随昼夜变换的 2.5D 小屋与 40 枚像素勋章",
      "cabin.desc": "切换「森林木屋」和「冬日圣诞」，感受昼夜暖光变化；雨雪天宠物还会踩水花、追落叶、打雪仗。",
      "cabin.forest": "🌲 森林木屋",
      "cabin.winter": "🎄 冬日圣诞",
      "cabin.day": "☀️ 白昼",
      "cabin.night": "🌙 夜晚",
      "medals.title": "像素勋章墙",
      "medals.desc": "记录偶遇、成长与小游戏高光时刻。",
      "medals.foot": "悬停查看其中 10 枚真实像素勋章，全部 40 枚可在应用内「成就」页收集解锁。",
      "install.kicker": "PRIVACY & INSTALL",
      "install.title": "轻量省电，放心常驻在你的 Mac 上",
      "install.desc": "无遥测、无账号、不读取内容正文。打开就能用，安静陪在你的桌面角落。",
      "trust.perfTitle": "轻量省电，安静常驻",
      "trust.perfDesc": "不打扰工作与续航，闲置时几乎感觉不到它的存在。",
      "trust.privTitle": "纯本地 · 零遥测",
      "trust.privDesc": "所有数据只保存在你的 Mac 上，绝不上传对话、内容、路径或密钥。",
      "trust.signTitle": "开箱即用 · 三语切换",
      "trust.signDesc": "下载拖进应用程序即可开启，支持简中、英语、日语随时切换。",
      "trust.mitTitle": "MIT 开源构建",
      "trust.mitDesc": "代码、像素素材与发行包同源公开。默认手动检查更新，透明可控。",
      "steps.title": "三步安装上手",
      "steps.s1Title": "下载 .dmg 安装包",
      "steps.s1Desc": "适用于搭载 Apple 芯片、运行 macOS 13 Ventura 或更新版本的 Mac。",
      "steps.s2Title": "拖入「应用程序」",
      "steps.s2Desc": "双击打开镜像，把 PawHerd 拖入 Applications 文件夹即可启动。",
      "steps.s3Title": "点菜单栏爪印开玩",
      "steps.s3Desc": "左键查看图鉴与玩具箱，右键进入宠物空间、切换中/英/日语言或检查更新。",
      "steps.buildToggle": "从源码自行构建（Swift 5.9+）",
      "steps.copy": "COPY",
      "steps.copied": "已复制！",
      "release.kicker": "LATEST RELEASE",
      "release.dlBtn": "下载此版本 .dmg",
      "release.allBtn": "查看历史版本 →",
      "cta.title": "准备好迎接你的第一只桌面伙伴了吗？",
      "cta.desc": "免费、开源、轻量常驻。下载打开就能遇见第一位小伙伴。",
      "footer.releases": "版本发布",
      "footer.issues": "反馈问题",
      "footer.changelog": "更新日志",
      "footer.note": "MIT License · 所有发行包均从公开源码构建。文中提及的应用名称与品牌标识归各自权利人所有。",
      "notes.fallback": [
        "新增「弹弓守卫」，从屋顶发射宠物，击退两侧偷零食的捣蛋怪，刷新纪录并解锁 8 枚新勋章。",
        "在小游戏中点击帮助按钮，即可查看操作方式与规则。",
        "持续优化桌面互动与体验细节，欢迎偶遇新伙伴。",
      ],
    },
    en: {
      "doc.title": "PawHerd — Turn your everyday Mac apps into pixel pets",
      "nav.skip": "Skip to content",
      "nav.toybox": "Toybox",
      "nav.companions": "Companions",
      "nav.cabin": "Cabin & Medals",
      "nav.install": "Privacy & Install",
      "nav.themeAria": "Toggle day and night theme",
      "nav.sfxAria": "Toggle 8-bit sound effects",
      "nav.download": "Download",
      "hero.pill": "Free · MIT Open Source",
      "hero.title": "Turn your everyday Mac apps into pixel desktop pets",
      "hero.subtitle": "They climb your windows, stack up, and chase red laser dots. Light on battery, local-only, quietly keeping you company every day.",
      "hero.downloadBtn": "Download for Mac (.dmg)",
      "hero.githubBtn": "View on GitHub",
      "hero.meta": "Apple silicon · macOS 13 Ventura+ · Free & open source · Zero telemetry",
      "hero.scrollCue": "Scroll to explore ↓",
      "finale.backTop": "Back to top ↑",
      "rail.s0": "Desktop",
      "rail.s1": "Toybox",
      "rail.s2": "Meet",
      "rail.s3": "Cabin",
      "rail.s4": "Privacy",
      "rail.s5": "Download",
      "stage.discovered": "found",
      "stage.laser": "Laser",
      "stage.summon": "Meet pet",
      "stage.canvasAria": "PawHerd interactive desktop playground",
      "stage.cabinAria": "Click the cabin to meet a new pet",
      "stage.teaser": "More secret companions await inside ✨",
      "stage.hint1": "Click to pet & chat",
      "stage.hint2": "Drag & drop",
      "stage.hint3": "Click cabin [!] to adopt",
      "stage.hint4": "Try the laser dot",
      "weather.clear": "Sunny",
      "weather.rain": "Rain",
      "weather.wind": "Breeze",
      "weather.snow": "Snow",
      "toybox.kicker": "TOYBOX",
      "toybox.title": "Open the Toybox — your windows become the game",
      "toybox.desc": "Right-click the cabin to launch 4 desktop mini-games. High scores and combos save automatically.",
      "toybox.medalsLabel": "RELATED MEDALS",
      "games.pinball.tab": "Pet Pinball",
      "games.pinball.title": "Pet Pinball",
      "games.pinball.desc": "Move your mouse to bounce pets on the trampoline across desktop windows. Play All-Hands or revive companions in Last Paw.",
      "games.slingshot.tab": "Slingshot Defense",
      "games.slingshot.title": "Slingshot Defense",
      "games.slingshot.desc": "Pull back the rooftop slingshot and launch pets to protect three snacks. Option-click mid-flight for a special move.",
      "games.hide.tab": "Hide & Seek",
      "games.hide.title": "Window Hide & Seek",
      "games.hide.desc": "Spot hiding pets in 20 seconds. Move a window aside and a pet peeking behind it might dash to another spot.",
      "games.laser.tab": "Laser Pointer",
      "games.laser.title": "Laser Pointer",
      "games.laser.desc": "Sweep the red dot along window edges. Watch some pets climb straight up while others flank around the corner.",
      "dex.kicker": "COMPANIONS",
      "dex.title": "Who will knock on your cabin door?",
      "dex.desc": "Just a sneak peek — discover more hidden friends on your own desktop, with new companions still joining the cabin.",
      "dex.summon": "Summon to desktop",
      "dex.toastSummon": "sent to the playground!",
      "dex.mysteryName": "???",
      "dex.mysteryChip": "Hidden · Expanding",
      "dex.mysteryHints": [
        "Hiding inside an app you open every day…",
        "More secret companions await inside the app ✨",
        "New friends are still moving into the cabin~",
        "Shh — some surprises are best met in person",
      ],
      "growth.s1Title": "Use your Mac as usual",
      "growth.s1Desc": "Quietly senses everyday app activity. No screen recording or accessibility permissions.",
      "growth.s2Title": "Spot [!] on the cabin",
      "growth.s2Desc": "Click the exclamation mark to meet a new companion at a gentle pace, then adopt if you like.",
      "growth.s3Title": "Grow without pressure",
      "growth.s3Desc": "Pets level up with active days and never lose levels, even if you take a week off.",
      "cabin.kicker": "CABIN & MEDALS",
      "cabin.title": "Day-night 2.5D cabin & 40 collectible medals",
      "cabin.desc": "Switch between Forest Cabin and Winter Holiday with warm lighting shifts. In desktop weather, pets splash puddles and toss snowballs.",
      "cabin.forest": "🌲 Forest Cabin",
      "cabin.winter": "🎄 Winter Holiday",
      "cabin.day": "☀️ Day",
      "cabin.night": "🌙 Night",
      "medals.title": "Pixel Medal Wall",
      "medals.desc": "Milestones for encounters, growth, and mini-games.",
      "medals.foot": "Hover to inspect 10 real pixel medals. Unlock all 40 in the in-app Achievements tab.",
      "install.kicker": "PRIVACY & INSTALL",
      "install.title": "Light on battery, built to be trusted",
      "install.desc": "Zero telemetry, no account, never reads your content. Open and enjoy a calm corner of your desktop.",
      "trust.perfTitle": "Light & Quiet",
      "trust.perfDesc": "Gentle on battery and focus — you barely notice it's there when idle.",
      "trust.privTitle": "Local-Only · No Telemetry",
      "trust.privDesc": "Everything stays on your Mac. Never uploads chats, content, paths, or keys.",
      "trust.signTitle": "Ready Out of the Box",
      "trust.signDesc": "Drag into Applications and launch. Switch between English, Chinese, and Japanese anytime.",
      "trust.mitTitle": "MIT Open Source",
      "trust.mitDesc": "Built directly from this public repository. Update checks are manual by default.",
      "steps.title": "Install in 3 steps",
      "steps.s1Title": "Download the .dmg",
      "steps.s1Desc": "Requires Apple silicon and macOS 13 Ventura or later.",
      "steps.s2Title": "Drag to Applications",
      "steps.s2Desc": "Open the disk image, drag PawHerd into Applications, and launch.",
      "steps.s3Title": "Click the menu bar paw",
      "steps.s3Desc": "Left-click for Pet Dex & Toybox. Right-click for Pet Space, language (EN/ZH/JA), and updates.",
      "steps.buildToggle": "Build from source (Swift 5.9+)",
      "steps.copy": "COPY",
      "steps.copied": "Copied!",
      "release.kicker": "LATEST RELEASE",
      "release.dlBtn": "Download .dmg",
      "release.allBtn": "All releases →",
      "cta.title": "Ready to meet your first desktop companion?",
      "cta.desc": "Free, open source, and gentle on battery. Launch once and your first friend appears.",
      "footer.releases": "Releases",
      "footer.issues": "Issues",
      "footer.changelog": "Changelog",
      "footer.note": "MIT License · Releases are built directly from public source. App names and brand marks belong to their respective owners.",
      "notes.fallback": [
        "Launch pets from the rooftop slingshot to defend your snacks in Slingshot Defense, track your scores and unlock eight new medals.",
        "Open the help button during a mini-game to see its controls and rules.",
        "Smoother desktop interactions and cozy polish — come meet a new friend.",
      ],
    },
    ja: {
      "doc.title": "PawHerd — いつもの Mac アプリをドット絵のデスクトップペットに",
      "nav.skip": "本文へ移動",
      "nav.toybox": "おもちゃ箱",
      "nav.companions": "仲間たち",
      "nav.cabin": "小屋とメダル",
      "nav.install": "安心と導入",
      "nav.themeAria": "昼夜モードを切り替え",
      "nav.sfxAria": "8-bit 効果音を切り替え",
      "nav.download": "ダウンロード",
      "hero.pill": "無料 · MIT オープンソース",
      "hero.title": "いつもの Mac アプリを、デスクトップで育つドット絵ペットに",
      "hero.subtitle": "ウィンドウを登ったり、積み重なったり、赤い点を追いかけたり。省電力でローカル完結、毎日のデスクにそっと寄り添います。",
      "hero.downloadBtn": "Mac 版をダウンロード (.dmg)",
      "hero.githubBtn": "GitHub ソース",
      "hero.meta": "Apple シリコン · macOS 13 Ventura+ · 無料オープンソース · テレメトリなし",
      "hero.scrollCue": "下へスクロール ↓",
      "finale.backTop": "トップへ戻る ↑",
      "rail.s0": "デスク",
      "rail.s1": "おもちゃ",
      "rail.s2": "仲間たち",
      "rail.s3": "小屋",
      "rail.s4": "安心",
      "rail.s5": "入手",
      "stage.discovered": "発見",
      "stage.laser": "レーザー",
      "stage.summon": "仲間を呼ぶ",
      "stage.canvasAria": "PawHerd デスクトップ体験ステージ",
      "stage.cabinAria": "小屋をクリックして新しい仲間に出会う",
      "stage.teaser": "ほかにも秘密の仲間が待っています ✨",
      "stage.hint1": "クリックでなでる",
      "stage.hint2": "ドラッグで運ぶ",
      "stage.hint3": "小屋の [!] でお迎え",
      "stage.hint4": "レーザーで遊ぶ",
      "weather.clear": "晴れ",
      "weather.rain": "雨",
      "weather.wind": "風と落ち葉",
      "weather.snow": "雪",
      "toybox.kicker": "TOYBOX",
      "toybox.title": "おもちゃ箱を開けば、いつものウィンドウが遊び場に",
      "toybox.desc": "小屋を右クリックして 4 種類のミニゲームを開始。ハイスコアや実績メダルが自動で記録されます。",
      "toybox.medalsLabel": "関連メダル",
      "games.pinball.tab": "ペットピンボール",
      "games.pinball.title": "ペットピンボール",
      "games.pinball.desc": "マウスでトランポリンを動かし、ウィンドウで跳ねる仲間をキャッチ。「全員キープ」とコンボ復活の「最後の1匹」を搭載。",
      "games.slingshot.tab": "パチンコ防衛",
      "games.slingshot.title": "パチンコ防衛",
      "games.slingshot.desc": "屋根のパチンコを引いて放し、おやつを守りましょう。飛行中に Option+クリックで空中特技が発動します。",
      "games.hide.tab": "ウィンドウかくれんぼ",
      "games.hide.title": "ウィンドウかくれんぼ",
      "games.hide.desc": "20 秒以内に隠れた仲間を発見。ウィンドウを動かすと、後ろの子が別の場所へ逃げることもあります。",
      "games.laser.tab": "レーザーポインター",
      "games.laser.title": "レーザーポインター",
      "games.laser.desc": "窓の縁に沿って赤い点を動かすと、まっすぐ登る子や角を回って先回りする子が追いかけます。",
      "dex.kicker": "COMPANIONS",
      "dex.title": "次は誰が小屋をノックするかな？",
      "dex.desc": "まずは数匹だけチラ見せ。ほかの仲間はあなたのデスクで出会ってね。新しい仲間もまだまだ追加中です。",
      "dex.summon": "上のデスクへ呼ぶ",
      "dex.toastSummon": "をステージに呼びました！",
      "dex.mysteryName": "???",
      "dex.mysteryChip": "秘密の仲間 · 追加中",
      "dex.mysteryHints": [
        "毎日ひらくあのアプリに隠れているかも…",
        "もっとたくさんの仲間がアプリの中で待っています ✨",
        "新しい仲間もまだまだお引っ越し中〜",
        "お楽しみはデスクトップで出会ってから！",
      ],
      "growth.s1Title": "いつも通り Mac を使う",
      "growth.s1Desc": "いつものアプリ利用を静かに見守ります。画面収録の権限は不要です。",
      "growth.s2Title": "小屋に [!] が出現",
      "growth.s2Desc": "感嘆符をクリックして新しい仲間に出会い、気に入ったらお迎えできます。",
      "growth.s3Title": "ゆっくり成長、レベル低下なし",
      "growth.s3Desc": "使った日数で成長し、しばらくお休みしてもレベルが下がることはありません。",
      "cabin.kicker": "CABIN & MEDALS",
      "cabin.title": "昼夜で光が変わる 2.5D 小屋と 40 枚のメダル",
      "cabin.desc": "「森のログハウス」と「冬のクリスマス」を切り替え可能。雨や雪の日には水たまり遊びや雪合戦も楽しめます。",
      "cabin.forest": "🌲 森のログハウス",
      "cabin.winter": "🎄 冬のクリスマス",
      "cabin.day": "☀️ 昼",
      "cabin.night": "🌙 夜",
      "medals.title": "ピクセルメダルウォール",
      "medals.desc": "出会い・成長・ミニゲームの思い出をコレクション。",
      "medals.foot": "10 枚の実物メダルをプレビュー中。全 40 枚はアプリの「実績」タブでアンロックできます。",
      "install.kicker": "PRIVACY & INSTALL",
      "install.title": "省電力で、毎日安心して使える",
      "install.desc": "テレメトリなし、アカウント不要、内容の中身は読み取りません。デスクの隅で静かに過ごします。",
      "trust.perfTitle": "かるくて静か、省電力",
      "trust.perfDesc": "作業やバッテリーの邪魔をせず、待機中はほとんど気になりません。",
      "trust.privTitle": "ローカル完結・テレメトリなし",
      "trust.privDesc": "データはすべて Mac の中に保存。会話・内容・パス・鍵は送信しません。",
      "trust.signTitle": "すぐ使えて 3 言語対応",
      "trust.signDesc": "アプリケーションに入れるだけ。日本語・英語・中国語をいつでも切り替え可能。",
      "trust.mitTitle": "MIT オープンソース",
      "trust.mitDesc": "公開リポジトリから直接ビルド。更新確認は初期設定で手動です。",
      "steps.title": "3 ステップですぐ開始",
      "steps.s1Title": ".dmg をダウンロード",
      "steps.s1Desc": "Apple シリコン搭載 Mac、macOS 13 Ventura 以降に対応。",
      "steps.s2Title": "アプリケーションへドラッグ",
      "steps.s2Desc": "ディスクイメージを開き、PawHerd を Applications に入れて起動します。",
      "steps.s3Title": "メニューバーの肉球をクリック",
      "steps.s3Desc": "左クリックで図鑑とおもちゃ箱、右クリックでペットスペース・言語切替・更新確認。",
      "steps.buildToggle": "ソースからビルド（Swift 5.9+）",
      "steps.copy": "COPY",
      "steps.copied": "コピー完了！",
      "release.kicker": "LATEST RELEASE",
      "release.dlBtn": "この版を .dmg で入手",
      "release.allBtn": "リリース一覧 →",
      "cta.title": "最初のデスクトップ仲間を迎えてみませんか？",
      "cta.desc": "無料・オープンソース・省電力。起動すればすぐ最初の仲間がやってきます。",
      "footer.releases": "リリース",
      "footer.issues": "不具合・要望",
      "footer.changelog": "変更履歴",
      "footer.note": "MIT License · 配布パッケージは公開ソースから直接ビルド。各アプリ名・ロゴの権利は各所有者に帰属します。",
      "notes.fallback": [
        "新しい「パチンコ防衛」では屋根からペットを飛ばしておやつを守り、記録を更新しながら新しいメダルを8個集められます。",
        "ミニゲーム中にヘルプボタンから操作方法とルールを確認できるようになりました。",
        "デスクトップの体験と細部をブラッシュアップ。新しい仲間との出会いをお楽しみに。",
      ],
    },
  };

  let currentLang = detectInitialLang();
  let currentTheme = localStorage.getItem("pawherd_theme") === "night" ? "night" : "day";
  let currentCabinTheme = "forest";
  let currentCabinTime = currentTheme;
  let currentGame = "pinball";
  let currentWeatherIdx = 0;
  let sfxEnabled = false;
  let audioCtx = null;
  let toastTimer = null;

  function detectInitialLang() {
    const saved = localStorage.getItem("pawherd_lang");
    if (saved && I18N[saved]) return saved;
    const nav = (navigator.language || "en").toLowerCase();
    if (nav.startsWith("zh")) return "zh";
    if (nav.startsWith("ja")) return "ja";
    return "en";
  }

  function t(key) {
    return (I18N[currentLang] && I18N[currentLang][key]) || I18N.en[key] || key;
  }

  function showToast(msg) {
    const el = document.getElementById("toast");
    if (!el) return;
    el.textContent = msg;
    el.classList.add("is-visible");
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => el.classList.remove("is-visible"), 2200);
  }

  // Tiny zero-asset Web Audio 8-bit synth
  function playSfx(type) {
    if (!sfxEnabled) return;
    try {
      if (!audioCtx) audioCtx = new (window.AudioContext || window.webkitAudioContext)();
      if (audioCtx.state === "suspended") audioCtx.resume();
      const now = audioCtx.currentTime;
      const osc = audioCtx.createOscillator();
      const gain = audioCtx.createGain();
      osc.connect(gain);
      gain.connect(audioCtx.destination);
      osc.type = "square";

      if (type === "chirp") {
        osc.frequency.setValueAtTime(520, now);
        osc.frequency.exponentialRampToValueAtTime(780, now + 0.08);
        gain.gain.setValueAtTime(0.06, now);
        gain.gain.exponentialRampToValueAtTime(0.001, now + 0.12);
        osc.start(now);
        osc.stop(now + 0.12);
      } else if (type === "pop") {
        osc.frequency.setValueAtTime(340, now);
        osc.frequency.exponentialRampToValueAtTime(660, now + 0.07);
        osc.frequency.exponentialRampToValueAtTime(880, now + 0.13);
        gain.gain.setValueAtTime(0.07, now);
        gain.gain.exponentialRampToValueAtTime(0.001, now + 0.16);
        osc.start(now);
        osc.stop(now + 0.16);
      } else if (type === "jump") {
        osc.frequency.setValueAtTime(280, now);
        osc.frequency.exponentialRampToValueAtTime(460, now + 0.06);
        gain.gain.setValueAtTime(0.05, now);
        gain.gain.exponentialRampToValueAtTime(0.001, now + 0.09);
        osc.start(now);
        osc.stop(now + 0.09);
      } else {
        osc.frequency.setValueAtTime(440, now);
        gain.gain.setValueAtTime(0.04, now);
        gain.gain.exponentialRampToValueAtTime(0.001, now + 0.06);
        osc.start(now);
        osc.stop(now + 0.06);
      }
    } catch (_) {
      // Ignore Web Audio blocks gracefully
    }
  }

  function setSfx(enabled) {
    sfxEnabled = enabled;
    const icon = enabled ? "🔊" : "🔇";
    for (const [btnId, iconId] of [["sfx-toggle", "sfx-icon"], ["stage-sfx-btn", "stage-sfx-icon"]]) {
      const btn = document.getElementById(btnId);
      const ic = document.getElementById(iconId);
      if (btn) btn.setAttribute("aria-pressed", String(enabled));
      if (ic) ic.textContent = icon;
    }
    if (enabled) playSfx("pop");
  }

  function applyTheme(theme, syncCabin = true) {
    currentTheme = theme === "night" ? "night" : "day";
    document.documentElement.dataset.theme = currentTheme;
    localStorage.setItem("pawherd_theme", currentTheme);
    const metaTheme = document.querySelector('meta[name="theme-color"]');
    if (metaTheme) metaTheme.setAttribute("content", currentTheme === "night" ? "#1B1926" : "#FBF3E4");
    const icon = document.getElementById("theme-icon");
    if (icon) icon.textContent = currentTheme === "night" ? "🌙" : "☀️";
    if (window.PawPlayground) window.PawPlayground.setTheme(currentTheme);
    if (syncCabin) {
      currentCabinTime = currentTheme;
      updateCabinView();
    }
  }

  function applyLanguage(lang) {
    if (!I18N[lang]) return;
    currentLang = lang;
    localStorage.setItem("pawherd_lang", lang);
    document.documentElement.lang = lang === "zh" ? "zh-CN" : lang;
    document.title = t("doc.title");

    document.querySelectorAll("[data-i18n]").forEach((el) => {
      const key = el.getAttribute("data-i18n");
      const val = t(key);
      if (typeof val === "string") el.textContent = val;
    });
    document.querySelectorAll("[data-i18n-aria]").forEach((el) => {
      const val = t(el.getAttribute("data-i18n-aria"));
      if (typeof val === "string") el.setAttribute("aria-label", val);
    });
    document.querySelectorAll(".lang-btn").forEach((btn) => {
      btn.setAttribute("aria-pressed", String(btn.dataset.lang === lang));
    });

    const weatherKey = WEATHERS[currentWeatherIdx];
    const wl = document.getElementById("weather-label");
    if (wl) wl.textContent = t(`weather.${weatherKey}`);

    renderToybox(currentGame);
    renderDex();
    renderMedals();
    // Only show localized fallback notes when live notes haven't replaced them
    if (!window.__pawLiveNotes) {
      renderNotesList(I18N[lang]["notes.fallback"]);
    }
  }

  function renderToybox(gameKey, animate = false) {
    currentGame = GAMES[gameKey] ? gameKey : "pinball";
    const data = GAMES[currentGame];
    document.querySelectorAll(".toy-tab").forEach((tab) => {
      const active = tab.dataset.game === currentGame;
      tab.classList.toggle("is-active", active);
      tab.setAttribute("aria-selected", String(active));
    });

    const gif = document.getElementById("toybox-gif");
    if (gif && gif.getAttribute("src") !== data.gif) {
      gif.setAttribute("src", data.gif);
      gif.setAttribute("alt", data.alt);
    }
    if (animate) {
      const media = document.getElementById("toybox-media");
      if (media) {
        media.classList.remove("is-switching");
        void media.offsetWidth;
        media.classList.add("is-switching");
      }
    }
    const badge = document.getElementById("toybox-badge");
    if (badge) badge.textContent = data.badge;

    const title = document.getElementById("toybox-title");
    if (title) title.textContent = t(`games.${currentGame}.title`);
    const desc = document.getElementById("toybox-desc");
    if (desc) desc.textContent = t(`games.${currentGame}.desc`);

    const controls = document.getElementById("toybox-controls");
    if (controls) {
      controls.innerHTML = "";
      (data.controls[currentLang] || data.controls.en).forEach((label) => {
        const span = document.createElement("span");
        span.className = "control-chip";
        span.textContent = label;
        controls.appendChild(span);
      });
    }

    const medals = document.getElementById("toybox-medals");
    if (medals) {
      medals.innerHTML = "";
      data.medals.forEach((idx) => {
        const m = MEDALS[idx];
        const chip = document.createElement("span");
        chip.className = "mini-medal";
        chip.innerHTML = `<img src="assets/medals/${m.file}" alt="" width="28" height="28" /><span>${m[currentLang] || m.en}</span>`;
        medals.appendChild(chip);
      });
    }
  }

  function renderDex() {
    const grid = document.getElementById("dex-grid");
    if (!grid) return;
    grid.innerHTML = "";

    // 4 starter peek cards (no category tags)
    const starters = PET_CATALOG.slice(0, 4);
    starters.forEach((pet, i) => {
      const card = document.createElement("article");
      card.className = "pet-card";
      card.dataset.anim = "card";
      card.style.setProperty("--stagger", String(i + 2));
      card.tabIndex = 0;
      const quipList = pet.quips[currentLang] || pet.quips.en;

      card.innerHTML = `
        <div class="pet-stage-box">
          <span class="dex-sprite" style="--sprite-url: url('assets/sprites/${pet.id}.png'); --cw: ${pet.cw}px; --ch: ${pet.ch}px;" aria-hidden="true"></span>
        </div>
        <div class="pet-name-row">
          <span class="pet-name">${pet.name}</span>
        </div>
        <p class="pet-quip">${quipList[0]}</p>
        <button class="pet-summon-btn" type="button">${t("dex.summon")}</button>
      `;

      const qEl = card.querySelector(".pet-quip");
      const poke = () => {
        const qs = pet.quips[currentLang] || pet.quips.en;
        qEl.textContent = qs[Math.floor(Math.random() * qs.length)];
        card.classList.remove("is-bouncing");
        void card.offsetWidth;
        card.classList.add("is-bouncing");
        playSfx("chirp");
      };

      card.addEventListener("click", (e) => {
        if (e.target.closest(".pet-summon-btn")) return;
        poke();
      });
      card.addEventListener("keydown", (e) => {
        if (e.key === "Enter" || e.key === " ") {
          e.preventDefault();
          poke();
        }
      });

      card.querySelector(".pet-summon-btn").addEventListener("click", (e) => {
        e.stopPropagation();
        if (window.PawPlayground) {
          window.PawPlayground.summonPet(pet.id);
          goToSlide(0);
          showToast(`${pet.name} ${t("dex.toastSummon")}`);
        }
      });

      grid.appendChild(card);
    });

    // 4 mystery silhouette cards
    const hints = t("dex.mysteryHints");
    MYSTERY_SLOTS.forEach((slot, idx) => {
      const card = document.createElement("article");
      card.className = "pet-card is-mystery";
      card.dataset.anim = "card";
      card.style.setProperty("--stagger", String(idx + 6));
      card.tabIndex = 0;

      card.innerHTML = `
        <div class="pet-stage-box">
          <span class="dex-sprite mystery-silhouette" style="--sprite-url: url('assets/sprites/${slot.id}.png'); --cw: ${slot.cw}px; --ch: ${slot.ch}px;" aria-hidden="true"></span>
          <span class="mystery-q pixel-font" aria-hidden="true">?</span>
        </div>
        <div class="pet-name-row">
          <span class="pet-name pixel-font">${t("dex.mysteryName")}</span>
        </div>
        <p class="pet-quip">${hints[idx % hints.length]}</p>
        <div class="mystery-chip">${t("dex.mysteryChip")}</div>
      `;

      const qEl = card.querySelector(".pet-quip");
      const tease = () => {
        const list = t("dex.mysteryHints");
        qEl.textContent = list[Math.floor(Math.random() * list.length)];
        card.classList.remove("is-bouncing");
        void card.offsetWidth;
        card.classList.add("is-bouncing");
        playSfx("jump");
      };

      card.addEventListener("click", tease);
      card.addEventListener("keydown", (e) => {
        if (e.key === "Enter" || e.key === " ") {
          e.preventDefault();
          tease();
        }
      });

      grid.appendChild(card);
    });
  }

  function renderMedals() {
    const shelf = document.getElementById("medals-shelf");
    if (!shelf) return;
    shelf.innerHTML = "";
    MEDALS.forEach((m, idx) => {
      const tile = document.createElement("div");
      tile.className = "medal-tile";
      tile.style.setProperty("--stagger", String(idx));
      const label = m[currentLang] || m.en;
      tile.title = label;
      tile.innerHTML = `<img src="assets/medals/${m.file}" alt="${label}" loading="lazy" />`;
      shelf.appendChild(tile);
    });
  }

  function updateCabinView(animate = false) {
    const img = document.getElementById("cabin-room-img");
    const stage = document.getElementById("cabin-stage");
    if (img) {
      const nextSrc = `assets/rooms/${currentCabinTheme}-${currentCabinTime}.webp`;
      if (img.getAttribute("src") !== nextSrc) {
        img.setAttribute("src", nextSrc);
        img.setAttribute("alt", `${currentCabinTheme} cabin ${currentCabinTime} scene`);
      }
    }
    if (stage) {
      stage.classList.toggle("is-night", currentCabinTime === "night");
      if (animate) {
        stage.classList.remove("is-switching");
        void stage.offsetWidth;
        stage.classList.add("is-switching");
      }
    }

    document.querySelectorAll("[data-cabin-theme]").forEach((btn) => {
      btn.classList.toggle("is-active", btn.dataset.cabinTheme === currentCabinTheme);
    });
    document.querySelectorAll("[data-cabin-time]").forEach((btn) => {
      btn.classList.toggle("is-active", btn.dataset.cabinTime === currentCabinTime);
    });
  }

  function renderNotesList(lines) {
    const ul = document.getElementById("release-notes-list");
    if (!ul || !Array.isArray(lines) || lines.length === 0) return;
    ul.innerHTML = "";
    lines.slice(0, 4).forEach((line) => {
      const li = document.createElement("li");
      li.textContent = line;
      ul.appendChild(li);
    });
  }

  function applyReleaseData(data) {
    const tag = data.tag_name || FALLBACK_VERSION;
    const date = (data.published_at || FALLBACK_DATE).slice(0, 10);
    const dmgAsset = (data.assets || []).find((a) => typeof a.name === "string" && a.name.endsWith(".dmg"));
    const dmgUrl = dmgAsset ? dmgAsset.browser_download_url : FALLBACK_DMG;
    const sizeMB = dmgAsset && dmgAsset.size ? `${(dmgAsset.size / 1048576).toFixed(1)} MB` : "";

    document.querySelectorAll("[data-download-link]").forEach((a) => a.setAttribute("href", dmgUrl));
    document.querySelectorAll("[data-version-text]").forEach((el) => { el.textContent = tag; });
    const pillVer = document.getElementById("release-version-pill");
    if (pillVer) pillVer.textContent = tag;
    const sizeBadge = document.getElementById("download-size-badge");
    if (sizeBadge) sizeBadge.textContent = sizeMB ? `${tag} · ${sizeMB}` : tag;
    const cardVer = document.getElementById("release-card-version");
    if (cardVer) cardVer.textContent = tag;
    const cardDate = document.getElementById("release-card-date");
    if (cardDate) cardDate.textContent = date;

    if (tag !== FALLBACK_VERSION && typeof data.body === "string" && data.body.trim()) {
      const bullets = data.body
        .split(/\r?\n/)
        .map((l) => l.replace(/^\s*[-*]\s+/, "").trim())
        .filter(Boolean);
      if (bullets.length > 0) {
        window.__pawLiveNotes = true;
        renderNotesList(bullets);
      }
    }
  }

  async function syncLatestRelease() {
    try {
      const cached = sessionStorage.getItem("pawherd_release");
      if (cached) {
        const parsed = JSON.parse(cached);
        if (Date.now() - parsed.ts < 30 * 60 * 1000 && parsed.data) {
          applyReleaseData(parsed.data);
          return;
        }
      }
    } catch (_) {}

    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 4000);
    try {
      const res = await fetch(RELEASES_API, { signal: controller.signal, headers: { Accept: "application/vnd.github+json" } });
      if (!res.ok) return;
      const data = await res.json();
      if (data && data.tag_name) {
        applyReleaseData(data);
        try {
          sessionStorage.setItem("pawherd_release", JSON.stringify({ ts: Date.now(), data }));
        } catch (_) {}
      }
    } catch (_) {
      // Offline or rate-limited — static v1.3.2 fallback stays active
    } finally {
      clearTimeout(timer);
    }
  }

  function wireControls() {
    // Theme toggle
    document.getElementById("theme-toggle")?.addEventListener("click", () => {
      applyTheme(currentTheme === "day" ? "night" : "day", true);
      playSfx("toggle");
    });

    // SFX toggles (navbar + stage)
    document.getElementById("sfx-toggle")?.addEventListener("click", () => setSfx(!sfxEnabled));
    document.getElementById("stage-sfx-btn")?.addEventListener("click", () => setSfx(!sfxEnabled));

    // Language switcher
    document.querySelectorAll(".lang-btn").forEach((btn) => {
      btn.addEventListener("click", () => {
        applyLanguage(btn.dataset.lang);
        playSfx("toggle");
      });
    });

    // Stage tools
    document.getElementById("tool-laser")?.addEventListener("click", (e) => {
      if (!window.PawPlayground) return;
      const on = window.PawPlayground.toggleLaser();
      e.currentTarget.setAttribute("aria-pressed", String(on));
    });

    document.getElementById("tool-weather")?.addEventListener("click", () => {
      currentWeatherIdx = (currentWeatherIdx + 1) % WEATHERS.length;
      const kind = WEATHERS[currentWeatherIdx];
      document.getElementById("weather-icon").textContent = WEATHER_ICONS[kind];
      document.getElementById("weather-label").textContent = t(`weather.${kind}`);
      window.PawPlayground?.setWeather(kind);
    });

    document.getElementById("tool-summon")?.addEventListener("click", () => {
      window.PawPlayground?.summonNext();
    });

    document.getElementById("cabin-hit-area")?.addEventListener("click", () => {
      window.PawPlayground?.summonNext();
    });

    // Toybox tabs
    document.querySelectorAll(".toy-tab").forEach((tab) => {
      tab.addEventListener("click", () => {
        renderToybox(tab.dataset.game, true);
        playSfx("toggle");
      });
    });

    // Cabin theme & time toggles
    document.querySelectorAll("[data-cabin-theme]").forEach((btn) => {
      btn.addEventListener("click", () => {
        currentCabinTheme = btn.dataset.cabinTheme;
        updateCabinView(true);
        playSfx("toggle");
      });
    });
    document.querySelectorAll("[data-cabin-time]").forEach((btn) => {
      btn.addEventListener("click", () => {
        currentCabinTime = btn.dataset.cabinTime;
        applyTheme(currentCabinTime, false);
        updateCabinView(true);
        playSfx("toggle");
      });
    });

    // Copy build command
    document.getElementById("copy-build-btn")?.addEventListener("click", async () => {
      const code = document.getElementById("build-cmd")?.textContent || "";
      try {
        await navigator.clipboard.writeText(code);
        showToast(t("steps.copied"));
        playSfx("chirp");
      } catch (_) {
        showToast("Copy manually");
      }
    });
  }

  // Full-Viewport Slide Deck Controller (translate3d Deck + Wheel/Trackpad Inertia + Keyboard + Rail + Progress Bar)
  let slides = [];
  let currentSlide = 0;
  let isAnimatingScroll = false;
  let wheelLockUntil = 0;
  let lastWheelTime = 0;
  let lastAbsDelta = 0;
  let ioObserver = null;

  function isFullpageMode() {
    const reduced = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    return !reduced && window.innerWidth >= 820 && window.innerHeight >= 560;
  }

  function applyFullpageClass() {
    const enabled = isFullpageMode();
    document.documentElement.classList.toggle("fp-enabled", enabled);
    if (!enabled) {
      slides.forEach((s) => s.classList.add("is-active"));
    }
    return enabled;
  }

  function updateSlideIndicators(index) {
    const fill = document.getElementById("slide-progress-fill");
    if (fill && slides.length > 0) {
      fill.style.width = `${((index + 1) / slides.length) * 100}%`;
    }

    document.querySelectorAll(".rail-dot").forEach((dot) => {
      const target = Number(dot.dataset.slideTarget);
      const active = target === index;
      dot.classList.toggle("is-active", active);
      if (active) {
        dot.setAttribute("aria-current", "true");
        const paw = document.getElementById("rail-paw");
        if (paw) {
          paw.style.transform = `translateY(${dot.offsetTop}px)`;
        }
      } else {
        dot.removeAttribute("aria-current");
      }
    });

    document.querySelectorAll(".nav-links a[data-slide-link]").forEach((a) => {
      a.classList.toggle("is-current", Number(a.dataset.slideLink) === index);
    });
  }

  function activateSlide(index) {
    slides.forEach((s, i) => {
      if (i === index) {
        s.classList.add("is-active");
      } else if (isFullpageMode()) {
        s.classList.remove("is-active");
      }
    });
  }

  function updateHashForSlide(index) {
    const target = slides[index];
    if (!target) return;
    const nextHash = index === 0 ? window.location.pathname + window.location.search : `#${target.id}`;
    try {
      history.replaceState(null, "", nextHash);
    } catch (_) {}
  }

  function goToSlide(index, instant = false, syncHash = true) {
    if (slides.length === 0) return;
    const clamped = Math.max(0, Math.min(slides.length - 1, index));
    if (clamped !== currentSlide) {
      document.documentElement.dataset.scrollDir = clamped > currentSlide ? "down" : "up";
    }
    currentSlide = clamped;
    const enabled = applyFullpageClass();
    updateSlideIndicators(clamped);
    if (syncHash) updateHashForSlide(clamped);

    const target = slides[clamped];

    if (!enabled) {
      target.scrollIntoView({ behavior: instant ? "auto" : "smooth", block: "start" });
      activateSlide(clamped);
      return;
    }

    target.scrollTop = 0;
    document.documentElement.style.setProperty("--slide-index", String(clamped));

    if (instant) {
      const track = document.getElementById("slide-track");
      if (track) {
        track.style.transition = "none";
        void track.offsetHeight;
        activateSlide(clamped);
        requestAnimationFrame(() => {
          track.style.transition = "";
        });
      } else {
        activateSlide(clamped);
      }
      isAnimatingScroll = false;
      wheelLockUntil = 0;
    } else {
      isAnimatingScroll = true;
      wheelLockUntil = performance.now() + 780;
      activateSlide(clamped);
      setTimeout(() => {
        isAnimatingScroll = false;
      }, 720);
    }
  }

  function canScrollElement(el, deltaY) {
    if (!el) return false;
    if (el.scrollHeight <= el.clientHeight + 3) return false;
    if (deltaY > 0) return el.scrollTop + el.clientHeight < el.scrollHeight - 3;
    if (deltaY < 0) return el.scrollTop > 3;
    return false;
  }

  function hasScrollableParent(el, deltaY, stopEl) {
    let cur = el;
    while (cur && cur !== stopEl && cur !== document.body && cur !== document.documentElement) {
      const style = window.getComputedStyle(cur);
      const overflowY = style.overflowY;
      if ((overflowY === "auto" || overflowY === "scroll") && canScrollElement(cur, deltaY)) {
        return true;
      }
      cur = cur.parentElement;
    }
    return false;
  }

  function syncSlideFromScroll() {
    if (isFullpageMode() || !slides.length) return;
    const mid = window.scrollY + window.innerHeight * 0.45;
    let best = 0;
    for (let i = 0; i < slides.length; i++) {
      if (slides[i].offsetTop <= mid) best = i;
    }
    if (best !== currentSlide) {
      document.documentElement.dataset.scrollDir = best > currentSlide ? "down" : "up";
      currentSlide = best;
      updateSlideIndicators(best);
    }
  }

  function initSlideController() {
    slides = Array.from(document.querySelectorAll(".slide"));
    if (slides.length === 0) return;

    const hash = window.location.hash;
    const initialIdx = hash ? Math.max(0, slides.findIndex((s) => `#${s.id}` === hash)) : 0;

    applyFullpageClass();
    goToSlide(initialIdx, true, false);
    requestAnimationFrame(() => updateSlideIndicators(currentSlide));

    // Wheel handler (smart trackpad inertia guard + internal slide scroll safety)
    window.addEventListener("wheel", (e) => {
      if (!isFullpageMode()) return;
      if (e.ctrlKey || Math.abs(e.deltaX) > Math.abs(e.deltaY)) return;

      const activeSlideEl = slides[currentSlide];
      if (hasScrollableParent(e.target, e.deltaY, activeSlideEl)) return;
      if (canScrollElement(activeSlideEl, e.deltaY)) return;

      const absY = Math.abs(e.deltaY);
      const now = performance.now();
      const timeGap = now - lastWheelTime;
      lastWheelTime = now;

      e.preventDefault();

      if (isAnimatingScroll || now < wheelLockUntil) {
        lastAbsDelta = absY;
        return;
      }
      const isMomentumTail = timeGap < 90 && absY <= lastAbsDelta && absY < 32;
      lastAbsDelta = absY;
      if (absY < 14 || isMomentumTail) return;

      const dir = e.deltaY > 0 ? 1 : -1;
      const next = currentSlide + dir;
      if (next >= 0 && next < slides.length) {
        goToSlide(next);
      }
    }, { passive: false });

    // Keyboard navigation
    window.addEventListener("keydown", (e) => {
      if (!isFullpageMode()) return;
      const tag = (e.target && e.target.tagName) || "";
      if (["INPUT", "TEXTAREA", "SELECT", "BUTTON", "SUMMARY"].includes(tag) || e.target?.isContentEditable) {
        return;
      }
      if (e.metaKey || e.ctrlKey || e.altKey) return;

      if (e.key === "ArrowDown" || e.key === "PageDown" || (e.key === " " && !e.shiftKey)) {
        e.preventDefault();
        goToSlide(currentSlide + 1);
      } else if (e.key === "ArrowUp" || e.key === "PageUp" || (e.key === " " && e.shiftKey)) {
        e.preventDefault();
        goToSlide(currentSlide - 1);
      } else if (e.key === "Home") {
        e.preventDefault();
        goToSlide(0);
      } else if (e.key === "End") {
        e.preventDefault();
        goToSlide(slides.length - 1);
      }
    });

    // Rail dots, next/top cues & navbar links
    document.querySelectorAll("[data-slide-target]").forEach((btn) => {
      btn.addEventListener("click", () => {
        goToSlide(Number(btn.dataset.slideTarget));
        playSfx("jump");
      });
    });

    document.querySelectorAll("[data-slide-link]").forEach((a) => {
      a.addEventListener("click", (e) => {
        e.preventDefault();
        goToSlide(Number(a.dataset.slideLink));
        playSfx("toggle");
      });
    });

    window.addEventListener("hashchange", () => {
      const h = window.location.hash;
      const idx = h ? slides.findIndex((s) => `#${s.id}` === h) : 0;
      if (idx >= 0 && idx !== currentSlide) {
        goToSlide(idx, false, false);
      }
    });

    // IntersectionObserver fallback for mobile / short viewports
    if ("IntersectionObserver" in window) {
      ioObserver = new IntersectionObserver((entries) => {
        if (isFullpageMode()) return;
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            entry.target.classList.add("is-active");
          }
        });
      }, { threshold: 0.14 });
      slides.forEach((s) => ioObserver.observe(s));
    }

    window.addEventListener("scroll", () => {
      syncSlideFromScroll();
    }, { passive: true });

    window.addEventListener("resize", () => {
      const enabled = applyFullpageClass();
      updateSlideIndicators(currentSlide);
      if (enabled) {
        document.documentElement.style.setProperty("--slide-index", String(currentSlide));
        window.scrollTo(0, 0);
      }
    });
  }

  document.addEventListener("DOMContentLoaded", () => {
    wireControls();
    applyTheme(currentTheme, true);
    applyLanguage(currentLang);
    updateCabinView();
    initSlideController();

    window.PawPlayground?.init({
      onDiscoveredChange: (count) => {
        const el = document.getElementById("discovered-count");
        if (el) el.textContent = `${count} / ?`;
      },
      onSfx: playSfx,
      getTeaser: () => t("stage.teaser"),
      getQuip: (id) => {
        const p = PET_CATALOG.find((item) => item.id === id);
        if (!p) return "♥";
        const qs = p.quips[currentLang] || p.quips.en;
        return qs[Math.floor(Math.random() * qs.length)];
      },
    });
    window.PawPlayground?.setTheme(currentTheme);

    syncLatestRelease();
  });
})();
