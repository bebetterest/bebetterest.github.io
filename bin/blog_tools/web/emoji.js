"use strict";

(() => {
  const groups = [];
  const entries = [];
  const normalize = (value) =>
    value
      .trim()
      .toLowerCase()
      .replace(/\uFE0F/g, "");

  // One entry per line: emoji, display name, then Chinese and English search terms.
  function add(group, aliases, rows) {
    const lines = rows.trim().split("\n");
    groups.push({ name: group, icon: lines[0].split(" ")[0] });
    for (const line of lines) {
      const [emoji, name] = line.trim().split(" ");
      entries.push({ emoji, name, group, keywords: normalize(`${line} ${group} ${aliases}`) });
    }
  }

  add(
    "表情",
    "心情 face mood",
    `
    😊 微笑 开心 smile happy
    😀 大笑 开心 grin happy
    😄 展颜 欢笑 smile joy
    😁 咧嘴笑 开心 grin
    😂 笑哭 哈哈 tears joy laugh
    🤣 笑翻 哈哈 rofl laugh
    😅 苦笑 汗 sweat
    😉 眨眼 wink
    🥰 喜爱 开心 爱心 love hearts
    😍 花痴 爱心眼 love heart eyes
    😎 酷 墨镜 cool sunglasses
    🤓 书呆子 眼镜 nerd glasses
    🤔 思考 想 问题 think
    🧐 观察 单片眼镜 monocle
    🤗 拥抱 抱抱 hug
    🤭 捂嘴 偷笑 giggle
    🙃 倒脸 微笑 upside down
    😮 惊讶 哇 surprise wow
    🤯 震惊 爆炸 mind blown
    🥹 感动 含泪 tears
    🥲 笑中带泪 smile tears
    😭 大哭 难过 伤心 cry sad
    🥺 委屈 请求 pleading
    😴 睡觉 困 sleep tired
    😤 生气 加油 huff angry
    😱 惊恐 害怕 scream fear
  `
  );
  add(
    "手势",
    "hand gesture",
    `
    👍 赞 棒 好 thumbs up like
    👎 踩 差 thumbs down dislike
    👏 鼓掌 喝彩 clap applause
    🙌 举手 欢呼 raise hands
    🫶 比心 爱心 heart love
    🤝 握手 合作 handshake deal
    🙏 感谢 谢谢 祈祷 thanks pray
    👋 挥手 你好 再见 wave hello bye
    💪 加油 力量 肌肉 strong muscle
    👌 好的 没问题 ok
    ✌️ 胜利 耶 peace victory
    🤞 祝好运 fingers crossed luck
    🤟 爱你 love
    👊 碰拳 fist bump
    ✋ 停止 举手 stop high five
    ☝️ 提醒 一 point up
    👆 向上 指上 point up
    👇 向下 指下 point down
    👉 向右 指右 point right
    👈 向左 指左 point left
    👀 眼睛 看 eyes look
  `
  );
  add(
    "写作",
    "writing write",
    `
    ✍️ 写字 记录 手写 hand pen
    📝 笔记 备忘 文章 memo note
    ✏️ 铅笔 编辑 pencil edit
    🖋️ 钢笔 墨水 fountain pen
    🖊️ 圆珠笔 笔 pen
    🪶 羽毛 羽毛笔 feather quill
    📖 阅读 打开书 open book read
    📚 书籍 读书 学习 books study
    📓 笔记本 日记 notebook journal
    📄 文档 论文 文件 page paper document
    📜 卷轴 历史 scroll
    🔖 书签 标记 bookmark
    📌 图钉 置顶 pin
    📍 定位 地点 location pin
    📎 回形针 附件 paperclip
    🗂️ 分类 索引 文件夹 index folder
    🗓️ 日历 日期 计划 calendar date
    💡 灵感 灯泡 想法 idea light bulb
    💭 想法 思绪 thought
    💬 对话 评论 聊天 chat comment
    ✉️ 信封 邮件 mail letter
    📰 新闻 报纸 news
    🎨 绘画 艺术 调色板 art palette
    📷 相机 照片 图片 camera photo
  `
  );
  add(
    "科研",
    "科学 研究 science research",
    `
    🔬 显微镜 实验 microscope
    🔭 望远镜 天文 telescope
    🧪 试管 实验 化学 test tube experiment
    🧬 基因 生物 遗传 dna
    🧫 培养皿 生物 petri dish
    ⚗️ 蒸馏器 化学 实验 chemistry
    ⚛️ 原子 物理 atom physics
    🧲 磁铁 物理 magnet
    🧠 大脑 智能 思维 brain ai
    📊 柱状图 图表 统计 数据 chart data
    📈 上升 增长 趋势 数据 chart up growth
    📉 下降 趋势 数据 chart down
    📐 三角尺 几何 数学 math ruler
    📏 直尺 长度 测量 ruler
    🧮 算盘 计算 数学 abacus math
    🔍 搜索 放大镜 查找 search find
    🧩 拼图 问题 解谜 puzzle
    🎓 毕业 学术 学位 education graduation
    ⏱️ 秒表 计时 性能 stopwatch timer
    ⚖️ 天平 权衡 balance
    🪐 行星 太空 planet space
  `
  );
  add(
    "技术",
    "科技 编程 tech coding",
    `
    💻 电脑 笔记本 代码 computer laptop code
    🖥️ 显示器 桌面 终端 computer desktop monitor terminal
    ⌨️ 键盘 输入 keyboard
    🖱️ 鼠标 mouse
    📱 手机 移动 phone mobile
    🤖 机器人 人工智能 robot ai
    🛠️ 工具 修复 tools fix
    🧰 工具箱 toolbox
    ⚙️ 齿轮 设置 配置 gear settings
    🔧 扳手 调试 wrench fix
    🐛 虫子 漏洞 错误 bug
    🌐 网络 地球 网站 web internet globe
    🛰️ 卫星 通信 satellite
    🔗 链接 网址 link url
    🔒 上锁 隐私 安全 lock privacy
    🔑 钥匙 密钥 key
    💾 保存 软盘 save disk
    📁 文件夹 目录 folder
    📦 包裹 依赖 打包 package box
    🔋 电池 能量 battery
    🔌 电源 插头 plug power
    📡 信号 天线 antenna
    🎧 耳机 音频 headphones
  `
  );
  add(
    "自然",
    "nature",
    `
    🌿 绿叶 草 herb leaf
    🌱 幼苗 成长 发芽 seedling grow
    🍀 幸运 四叶草 luck clover
    🍃 叶子 风 leaf wind
    🍂 落叶 秋天 autumn leaves
    🍁 枫叶 秋天 maple leaf
    🌳 大树 森林 tree forest
    🌲 松树 森林 pine tree
    🌸 樱花 春天 flower blossom
    🌻 向日葵 夏天 sunflower
    🌷 郁金香 花 tulip flower
    🌹 玫瑰 花 rose flower
    ☀️ 太阳 晴天 阳光 sun sunny
    🌙 月亮 夜晚 moon night
    🌈 彩虹 rainbow
    ☁️ 云 多云 cloud
    🌧️ 下雨 天气 rain
    ❄️ 雪花 冬天 snow winter
    🌊 海浪 大海 ocean wave
    🏔️ 雪山 山峰 mountain
    🌍 地球 世界 earth world
    🦋 蝴蝶 butterfly
    🐱 猫咪 cat
    🐶 小狗 dog
    🐼 熊猫 panda
    🐳 鲸鱼 whale
  `
  );
  add(
    "庆祝",
    "celebrate party",
    `
    🎉 礼花 恭喜 祝贺 tada congratulations
    🥳 派对 生日 birthday
    🎊 彩带 恭喜 confetti
    🎈 气球 生日 balloon
    🎂 蛋糕 生日 birthday cake
    🎁 礼物 生日 gift present
    🥂 干杯 cheers
    🍻 啤酒 干杯 beer cheers
    ☕ 咖啡 休息 coffee break
    🍵 茶 休息 tea
    🍰 甜点 蛋糕 cake
    🎵 音乐 音符 music note
    🎆 烟花 新年 fireworks
    🏆 奖杯 获胜 trophy win
    🥇 金牌 第一名 medal first
    🏅 奖牌 成就 medal award
    🎯 目标 命中 target goal
    🚀 火箭 发射 发布 上线 rocket launch
    🔥 火焰 热门 fire hot
    ✨ 闪耀 星光 sparkles
    🌟 闪亮星星 star
    💯 满分 一百 100 hundred
  `
  );
  add(
    "符号",
    "symbol",
    `
    ❤️ 爱心 红心 喜欢 red heart love
    🧡 橙心 orange heart
    💛 黄心 yellow heart
    💚 绿心 green heart
    💙 蓝心 blue heart
    💜 紫心 purple heart
    🖤 黑心 black heart
    🤍 白心 white heart
    💔 心碎 broken heart
    ⭐ 星星 收藏 star favorite
    ⚡ 闪电 快速 lightning fast
    ✅ 完成 对勾 正确 通过 check done
    ❌ 错误 叉 失败 cross error fail
    ⚠️ 警告 注意 warning
    🚧 施工 进行中 construction wip
    ⏳ 沙漏 等待 时间 hourglass wait
    ❓ 问号 问题 question
    ❗ 感叹号 重要 注意 exclamation
    🆕 新增 更新 new
    🔔 铃铛 提醒 通知 bell
    ➡️ 右箭头 下一步 arrow right
    ⬅️ 左箭头 返回 arrow left
    ⬆️ 上箭头 arrow up
    ⬇️ 下箭头 arrow down
    🔄 刷新 同步 循环 refresh sync
    ♻️ 回收 循环 recycle
  `
  );

  function search(query = "", group = "") {
    const needle = normalize(query);
    const terms = needle.split(/\s+/);
    const matches = entries.filter((entry) => (!group || entry.group === group) && terms.every((term) => entry.keywords.includes(term)));
    if (needle) matches.sort((a, b) => Number(b.name === needle) - Number(a.name === needle));
    return matches.map(({ emoji, name }) => ({ emoji, name }));
  }

  window.emojiCatalog = { groups, search };
})();
