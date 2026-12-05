(() => {
  "use strict";

  const EPISODE_ID = "e09";
  const STORAGE_KEY = "daming-cinema-reading-v1";
  const APP_ICON = "../大明王朝iOS/assets/app-icon-192.png";

  const SCENES = [
    {
      id: "s1",
      no: "壹",
      date: "1449 · 七月",
      title: "贡马两千，绝婚一场",
      question: "减下一笔赏银，为什么会换来四路骑兵？",
      eventIds: ["e1449_gonggong"],
      cast: ["yexian", "wangzhen", "zhu_qizhen", "hu_ying"],
      duration: 2,
      lede: "大同的塘报还没有送到京城，朝贡账上先少了一笔赏银。也先把这当成翻脸的理由，王振则把边警当成劝皇帝亲征的理由。",
      cost: "朝贡赏赉由羁縻变成衅端，减省之银换来四路入寇之骑。",
      hook: "二十万人出居庸关，粮草未集，退路已被王振自己选定。"
    },
    {
      id: "s2",
      no: "贰",
      date: "1449 · 八月",
      title: "土木堡没有水",
      question: "二十万人的进退，为什么只由一个人决定？",
      eventIds: ["e1449_tumu", "e1449_wangzhen_si"],
      cast: ["zhu_qizhen", "wangzhen", "shi_heng", "zhu_qiyu"],
      duration: 2,
      lede: "皇帝离京以后，前线不再只是军报。粮、马、路线、井水，每一件都在同一支队伍里计算；而没有水的人，先失去的是判断。",
      cost: "京营精锐尽没，皇帝本人成为俘虏，大明第一次要用一座城去赎回君权。",
      hook: "王振死了，皇帝还在敌营。北京城里，必须有人决定下一道命令由谁发出。"
    },
    {
      id: "s3",
      no: "叁",
      date: "1449 · 八月末",
      title: "南迁者，该杀",
      question: "国家失去君主时，谁有资格替它作决定？",
      eventIds: ["e1449_dingce"],
      cast: ["sun_taihou", "zhu_qiyu", "yuqian", "xu_youzhen"],
      duration: 1,
      lede: "败报入京，满朝先算的是往哪里退。于谦把问题改了：不退，谁来守；不守，京城还归谁。孙太后命郕王监国，群臣再请，御座随之换人。",
      cost: "南迁之议被压下，郕王即位，英宗被遥尊为太上皇；残兵、粮储、兵权在数日内重排。",
      hook: "也先押着太上皇叩关时，城上要先回答：这到底是君命，还是敌命？"
    },
    {
      id: "s4",
      no: "肆",
      date: "1449 · 十月",
      title: "九门全闭",
      question: "把百姓留在城内，把胜负押到城外，是勇敢还是残忍？",
      eventIds: ["e1449_beijing"],
      cast: ["yuqian", "zhu_qiyu", "shi_heng", "yexian"],
      duration: 2,
      lede: "于谦不遣使、不议和，只令尽闭九门。残兵若退进城，守的是家眷；列阵城外，退一步便是整座京城。",
      cost: "残兵被军法钉在城外，社稷之名第一次压过在位之君。",
      hook: "德胜门火起，也先才发现手里的人质换不来一座城。"
    },
    {
      id: "s5",
      no: "伍",
      date: "1449 · 十月十三—十五",
      title: "德胜门五日",
      question: "打赢一场仗，能解决手里的人质吗？",
      eventIds: ["e1449_weicheng"],
      cast: ["yexian", "yuqian", "shi_heng", "zhu_qizhen"],
      duration: 2,
      lede: "火铳藏在空舍旁，城墙上的矢石压住西门。五天后，也先要算的不是怎样进城，而是怎样带着俘虏回去。",
      cost: "瓦剌挟君索和之术失效，京师围解，北边压力暂缓而未除。",
      hook: "人质既已无用，也先索性把太上皇送回去；南宫的门，从此锁了七年。"
    },
    {
      id: "s6",
      no: "陆",
      date: "1450 · 八月",
      title: "南宫锁",
      question: "一个活着的前皇帝，为什么比瓦剌骑兵更难处置？",
      eventIds: ["e1450_nangong"],
      cast: ["zhu_qizhen", "zhu_qiyu", "qian_huanghou", "yexian"],
      duration: 1,
      lede: "也先放人，换的是勘合与马市重开。景泰帝接回兄长，却只许一舆二马迎于关外，然后把南宫门锁上。",
      cost: "贡市重开换回太上皇，明廷省下一场战，却背上一个活名分。",
      hook: "名分既在，储位便坐不稳；景泰三年，东宫要换人。"
    },
    {
      id: "s7",
      no: "柒",
      date: "1452 · 五月",
      title: "把侄子换成儿子",
      question: "外敌退去以前，皇位为什么先转向了家里人？",
      eventIds: ["e1452_yichu"],
      cast: ["zhu_qiyu", "zhu_jianshen", "yuqian", "sun_taihou"],
      duration: 1,
      lede: "易储不是家务，而是把监国时的权宜硬改成世系。景泰帝要的不是一个更合适的太子，而是一个能让自己这一支继续坐御座的名字。",
      cost: "监国的权宜被改成世系，储位一空，朝臣的进退全系于此。",
      hook: "朱见济一夭，储位复悬；也先死于漠北那年，南宫仍锁着。"
    },
    {
      id: "s8",
      no: "捌",
      date: "1455",
      title: "漠北的那个人也死了",
      question: "俘过皇帝的人倒下以后，明朝真的安全了吗？",
      eventIds: ["e1455_yexian_si"],
      cast: ["yexian", "zhu_qiyu", "yuqian", "zhu_qizhen"],
      duration: 1,
      lede: "也先死后，瓦剌重新分裂，宣大边报渐稀。外敌带来的压力一退，朝堂便把余力全用在南宫、储位和夺门那笔账上。",
      cost: "瓦剌分裂，北边减压；外患一退，朝堂腾出手算夺门那笔账。",
      hook: "景泰八年正月，一场病把南宫的门撞开，年号当夜就改了。"
    },
    {
      id: "s9",
      no: "玖",
      date: "1457 · 正月至二月",
      title: "一场无罪之罪",
      question: "救国者为什么必须死在国法之下？",
      eventIds: ["e1457_duomen", "e1457_yuqian", "e1457_jingtai_si"],
      cast: ["yuqian", "zhu_qizhen", "shi_heng", "xu_youzhen"],
      duration: 3,
      lede: "夺门只用了一夜，清算却要把八年改写成罪。于谦没有实罪，于是诏狱发明了一个罪名：意欲。",
      cost: "守城之功被改写成迎立之罪，景泰朝兵部与京营班底清算殆尽。",
      hook: "于谦死，郕王还在西内；二月，那位废帝也跟着没了。下一集，西厂与流民从这场清算后的朝廷里长出来。"
    }
  ];

  const EPISODE_PEOPLE = [
    "yuqian",
    "zhu_qizhen",
    "zhu_qiyu",
    "yexian",
    "wangzhen",
    "sun_taihou",
    "shi_heng",
    "xu_youzhen",
    "cao_jixiang",
    "qian_huanghou",
    "zhu_jianshen",
    "hu_ying"
  ];

  const PERSON_FALLBACK = {
    yuqian: {
      name: "于谦",
      role: "兵部尚书 · 北京保卫战",
      years: "1398—1457",
      arc: "以一身系京师存亡，社稷既定而死于复辟",
      bio: "于谦在土木之变后力斥南迁，拥立景泰帝，整饬京营，列阵九门，击退也先。夺门之变后，他以“意欲迎立外藩”被杀。他是全书危机—应对—代价闭环最完整的人物。",
      deeds: [["1449", "擢兵部尚书，督九门战守"], ["1450", "加少保，立团营"], ["1457", "夺门后处死，刑场西市、崇文门外两说"]],
      stages: []
    },
    zhu_qizhen: {
      name: "朱祁镇",
      role: "明英宗 · 两度在位",
      years: "1427—1464",
      arc: "宠宦亲征败于土木，夺门复辟，杀于谦而罢殉葬",
      bio: "朱祁镇九岁即位，正统十四年听王振之议亲征，土木堡兵败被俘。景泰朝将他遥尊为太上皇，幽居南宫。1457年夺门复辟后，他改元天顺，清算景泰旧臣并杀于谦。",
      deeds: [["1449", "土木堡兵败被俘"], ["1450", "放归后幽居南宫"], ["1457", "夺门复辟"]],
      stages: []
    },
    zhu_qiyu: {
      name: "朱祁钰",
      role: "景泰皇帝 · 北京保卫战",
      years: "1428—1457",
      arc: "临危受命守京师，易储与夺门中失位",
      bio: "朱祁钰在土木之变后监国并即位，专任于谦守住北京。英宗归国后被他幽居南宫；景泰三年易储，动摇朝局。夺门后被废，旋薨。",
      deeds: [["1449", "监国并即位"], ["1450", "迎英宗归，居南宫"], ["1457", "夺门后被废"]],
      stages: []
    },
    yexian: {
      name: "也先",
      role: "瓦剌太师",
      years: "？—1455",
      arc: "俘明英宗而攻不下北京，终死于内部争斗",
      bio: "也先统一瓦剌诸部，以贡马与婚约受挫为名分道入寇，土木堡俘获英宗。北京城下受挫后退兵，后自立可汗，因内部纷争被杀。",
      deeds: [["1449", "分道入寇，俘英宗"], ["1449", "攻北京不克"], ["1455", "死于瓦剌内乱"]],
      stages: []
    },
    wangzhen: {
      name: "王振",
      role: "司礼监掌印太监",
      years: "？—1449",
      arc: "以皇帝近侍掌批红，劝亲征而死于乱军",
      bio: "王振自幼侍英宗，掌司礼监后权势极盛。正统十四年劝英宗仓促亲征，土木堡败后死于乱军。",
      deeds: [["1435", "掌司礼监"], ["1449", "劝帝亲征"], ["1449", "死于土木堡"]],
      stages: []
    },
    sun_taihou: {
      name: "孙太后",
      role: "宣宗皇后 · 英宗生母",
      years: "1400—1462",
      arc: "定策监国与即位，晚年见夺门与于谦之死",
      bio: "土木之变后，孙太后命郕王监国，并准许群臣拥立景泰帝。夺门之际，她的态度史载不一。于谦死后，史载她嗟悼累日。",
      deeds: [["1449", "命郕王监国"], ["1457", "夺门之变"]],
      stages: []
    },
    shi_heng: {
      name: "石亨",
      role: "京营将领 · 夺门功臣",
      years: "？—1460",
      arc: "北京守城有功，夺门后擅权而败死",
      bio: "石亨自土木溃回，被用于北京保卫战，守德胜门有功。景泰末参与夺门，封忠国公，后以谋反下狱瘐死。",
      deeds: [["1449", "守德胜门"], ["1457", "参与夺门"], ["1460", "谋反败死"]],
      stages: []
    },
    xu_youzhen: {
      name: "徐有贞",
      role: "翰林侍讲 · 夺门谋主",
      years: "1407—1472",
      arc: "以星象倡南迁被斥，后借夺门入阁",
      bio: "徐有贞原名徐珵，土木之变后倡南迁，被于谦斥退。景泰末与石亨、曹吉祥谋划夺门，复辟后入阁，力主杀于谦。",
      deeds: [["1449", "倡南迁"], ["1457", "谋划夺门"], ["1457", "力主杀于谦"]],
      stages: []
    },
    cao_jixiang: {
      name: "曹吉祥",
      role: "宦官 · 夺门功臣",
      years: "？—1461",
      arc: "以内廷应夺门，后因曹钦之乱败亡",
      bio: "曹吉祥在夺门之夜以内廷应石亨，复辟后总督京营。1461年其嗣子曹钦发动兵变，事败后曹吉祥被处死。",
      deeds: [["1457", "参与夺门"], ["1461", "曹钦之乱败亡"]],
      stages: []
    },
    qian_huanghou: {
      name: "钱皇后",
      role: "英宗皇后",
      years: "1426—1468",
      arc: "英宗被俘后昼夜哭祷，南宫岁月与英宗相守",
      bio: "钱皇后在英宗被俘后忧思成疾。英宗居南宫时供给裁减，史载她以针绣补贴衣食。英宗临终遗诏罢宫妃殉葬，与她有关。",
      deeds: [["1449", "英宗被俘后守候"], ["1450—1457", "南宫岁月"]],
      stages: []
    },
    zhu_jianshen: {
      name: "朱见深",
      role: "英宗长子 · 成化皇帝",
      years: "1447—1487",
      arc: "幼历储位风波，后来为于谦平反、追复景泰帝号",
      bio: "朱见深两岁逢土木之变，先被立为太子，景泰三年被废为沂王。夺门后复立，1464年即位。成化初为于谦平反，并为景泰帝追复帝号。",
      deeds: [["1452", "被废为沂王"], ["1457", "复立为太子"], ["1464", "即位"]],
      stages: []
    },
    hu_ying: {
      name: "胡濙",
      role: "礼部尚书",
      years: "1375—1463",
      arc: "历事六朝，在迎复与朝仪之间维持名分",
      bio: "胡濙历仕建文至天顺，长期掌礼部。英宗归国与朝仪安排均须经礼部，他在名分与实权之间承担了大量程序工作。",
      deeds: [["1450", "议迎复仪注"], ["1457", "夺门后朝局更替"]],
      stages: []
    }
  };

  const PERSON_STAGE_DOSSIERS = {
    zhu_qizhen: [
      {
        year: "1427—1435",
        title: "深宫储君",
        text: "宣德二年生于北京，为宣宗长子。出生时父亲尚在壮年，朝局刚从永乐末年的继统争议中缓下来。宣德十年宣宗崩，朱祁镇九岁即位，国号改元正统。一个没有亲政经验的孩子被推到御座上，他的信任先落在祖母张太后、三杨与身边近侍身上；王振正是从东宫旧侍的位置开始靠近权力的。"
      },
      {
        year: "1435—1442",
        title: "太后、三杨与少年天子",
        text: "正统初年，张太后尚在，杨士奇、杨荣、杨溥主持阁务，朝廷维持仁宣以来的宽松局面。朱祁镇开始学习批阅章奏，但真正决定进退的仍是太后与外廷老臣。王振掌司礼监，替皇帝读奏疏、传旨意，权力还隔着一层帘子。这个阶段决定了英宗日后的政治习惯：他更信任自幼陪伴的近侍，不容易把外朝谏议当成真正的约束。"
      },
      {
        year: "1442—1449",
        title: "亲政与王先生",
        text: "张太后崩、三杨相继老去后，王振渐掌批红与内廷。英宗亲政，朝臣对王振多屈膝，边备、军屯与京营却在表面承平里继续松弛。麓川之役耗费大量转饷，北方瓦剌则在也先手中重新合拢。英宗并非完全不知边警，但他把判断交给了最亲近的“王先生”；对一个从小在深宫长大的皇帝来说，忠诚比制度距离更可信。"
      },
      {
        year: "1449",
        title: "土木堡与俘虏",
        text: "也先以贡马减赏、婚约受挫为名入寇，大同失利。王振劝英宗亲征，百官谏阻无效，两天内仓促集结京营出居庸关。军至大同，前线败报不断，回师途中又因路线与辎重拖延，最终在土木堡被瓦剌追及。移营失水，军阵崩溃，京营精锐尽没，随行大臣死者甚众，英宗本人被俘。这是他一生最大的断裂：皇帝第一次成为敌营中的人质，京城的合法性也被迫另找出口。"
      },
      {
        year: "1450—1457",
        title: "南宫七年",
        text: "景泰元年，也先见挟君索价无效，将英宗送还。景泰帝只以简礼迎于居庸关，安置南宫，不朝会、不宴群臣，门禁与供给都受裁抑。英宗从天下之主变成必须被防范的活名分。景泰三年朱见深被废，储位转出英宗一系，南宫与沂王成了朝臣不能公开议论的旧账。七年里，他的复辟可能一直存在，缺的只是掌门钥、传牌与愿意下注的人。"
      },
      {
        year: "1457—1464",
        title: "复辟、清算与晚年",
        text: "景泰八年正月，石亨、徐有贞、曹吉祥趁景帝病重破南宫门，迎英宗复位，改元天顺。复辟后，景泰所任兵部与京营班底被清算，于谦以“意欲迎立外藩”被杀。夺门功臣迅速坐大，石亨、曹吉祥又先后成为新的威胁；英宗在天顺年间倚李贤等人收拾朝局。1464年病逝前遗诏罢宫妃殉葬。他两度在位，第一次失去京营与人身自由，第二次用一场政变换回御座，也把救国者写成了罪人。"
      }
    ],
    zhu_qiyu: [
      {
        year: "1428—1449",
        title: "无继位预期的郕王",
        text: "宣德三年生，宣宗次子，封郕王。作为皇帝次子，他原本不在储位序列里，成长路径更接近宗室藩王，而非被当作未来天子培养。土木之变前，他在朝局中的存在感有限，这也意味着他没有英宗与王振那样的东宫旧班底，临危即位后必须依靠孙太后、外廷与于谦等新形成的权力关系。"
      },
      {
        year: "1449 · 八月",
        title: "监国与京师无主",
        text: "土木败报入京，英宗被俘，京营精锐尽没。孙太后命郕王监国，总督百官，却不立即正大位，把名分留待群臣再请。朝议中有人主张南迁，于谦力斥，要求坚守京师。朱祁钰此时做出的关键判断，是把守城与兵权交给于谦，并允许调两京、河南、山东备倭与备操军入卫。他接手的是一个没有皇帝、没有完整军队、也没有退路的北京。"
      },
      {
        year: "1449 · 九月—十月",
        title: "景泰即位与北京保卫战",
        text: "群臣三请后，郕王即皇帝位，遥尊英宗为太上皇，以次年为景泰元年。新君使京城重新拥有发号施令的朝廷，也先手中的人质因此贬值。十月瓦剌兵临城下，于谦列阵九门之外，石亨守德胜门，孙镗等分守诸门。数日不克后，也先退兵。朱祁钰在危机中完成了从藩王到战时皇帝的转换；他的合法性来自守城成功，也从此被“英宗仍活着”这一事实持续牵制。"
      },
      {
        year: "1450—1452",
        title: "迎兄、团营与易储",
        text: "景泰元年，也先送还英宗，朱祁钰以简礼迎回，安置南宫。与此同时，于谦整编三大营为团营，重修九边与京营军实，北边压力暂时下降。政治上，景泰帝却无法接受皇位只作临时安排：景泰三年，他废英宗子朱见深，立己子朱见济为太子。易储把战时的权宜改成世系，也把南宫、沂王与朝臣的进退绑在一起。"
      },
      {
        year: "1453—1457",
        title: "丧子、病重与失位",
        text: "朱见济不久夭折，储位复空，请复沂王的奏议再起，景泰帝以杖谪压制。也先死后，北边进一步减压，朝堂更有余力计算储位与旧账。景泰八年正月，景帝病重，石亨、徐有贞、曹吉祥破南宫迎英宗复位。朱祁钰被废为郕王，迁西内，不久薨。官书只记“郕王薨”，死因有不同说法，成为疑案；景泰一系的名分与兵部班底随即被清算。"
      }
    ],
    yexian: [
      {
        year: "十五世纪前期",
        title: "瓦剌太师的合纵",
        text: "也先出身瓦剌绰罗斯部，父脱欢已统一瓦剌诸部。也先继任太师后继续向东西扩张，收哈密、沙州，联络兀良哈与建州，使漠北长期分裂的诸部重新形成可动员的骑兵力量。他并非只靠掠夺：朝贡、马市、婚约与使团人数都是与明廷议价的手段。明廷以赏赉羁縻，也先则把虚报贡使、增加马价变成常态财源。"
      },
      {
        year: "1449 · 七月",
        title: "贡马、绝婚与四路入寇",
        text: "也先报贡马两千余，王振认为虚报，令礼部核减赏赐，又拒绝议定婚约。也先以“求婚不许、赏赐不敷”为名分道入寇，大同、宣府边境同时告急。他要的是价格、贡道与政治承认；明廷却把这当成一次可以省钱的礼部事务。减赏省下的银，最终换来一支仓促出塞的京营。"
      },
      {
        year: "1449 · 八月",
        title: "土木堡俘获英宗",
        text: "英宗亲征军在大同前线失利后回师，路线与辎重反复拖延。也先轻骑追击，在土木堡截住明军。移营取水时阵形崩溃，京营精锐尽失，英宗被俘。也先获得的不是一座城，而是一个可以挟持的皇帝；他随即押着英宗沿边叩关，希望用君命换开城门、金帛与旧例赏赐。"
      },
      {
        year: "1449 · 十月",
        title: "北京城下的失效",
        text: "明廷另立景泰帝、遥尊英宗为太上皇，于谦又闭九门列阵城外。也先抵德胜门、西直门，挟太上皇索和，城上以“国有君矣”回应。石亨诱敌、神机营火铳与勤王军逼近，使瓦剌既不能破城，又担心归路被截。五日后也先拔营北退。此役之后，他手里的人质不再能兑换明朝的城池，只能拿去换贡市与马价。"
      },
      {
        year: "1450—1455",
        title: "送还英宗与漠北之死",
        text: "景泰元年，也先送还英宗，转求恢复贡市与马价。此后他自立为“大元田盛大可汗”，却未能把瓦剌诸部真正编成一个稳定政权。因夺分地、杀属部，也先与阿剌知院等发生冲突，最终败走被杀，死状史载不一。瓦剌重新分裂，鞑靼再起，明朝北边压力暂时下降；朝堂也由此腾出手来处理南宫与储位。"
      }
    ],
    sun_taihou: [
      {
        year: "1399—1435",
        title: "从贵妃到太后",
        text: "孙氏入宫后为宣宗贵妃，英宗朱祁镇出生后地位进一步稳固。宣宗废胡皇后，立孙氏为后；宣德十年宣宗崩，英宗九岁即位，孙氏成为皇太后。正统初年的朝政主要由张太皇太后、三杨与外廷维持，孙太后并没有像张太后那样长期主导政务，但作为皇帝生母，她在皇位继承与宫廷名分上拥有不可替代的合法性。"
      },
      {
        year: "1449 · 八月—九月",
        title: "土木败报后的定策",
        text: "英宗被俘、京营溃败后，孙太后命郕王朱祁钰监国，随后同意群臣拥立其为帝，遥尊英宗为太上皇。这个安排同时解决了两个问题：北京需要一个能发号施令的君主，也先手里的英宗则失去唯一性。孙太后没有立即废掉英宗一系的名分，保留了后来南宫与沂王问题的根。她在这场危机中不是军事决策者，却是皇位合法性的授予者。"
      },
      {
        year: "1450—1452",
        title: "迎复与易储之间",
        text: "英宗归国后居南宫，孙太后作为生母与前任皇太后，处在景泰帝、英宗和朝臣之间。景泰三年易储，朱见深被废，皇位继承从英宗一系转向景泰一系。孙太后并未能阻止这一变化。她的存在使南宫始终保有一条通往旧合法性的线，但这条线在没有兵权与门钥时，只能等待政局再次翻转。"
      },
      {
        year: "1457",
        title: "夺门之夜与沉默",
        text: "石亨、徐有贞、曹吉祥发动夺门，迎英宗复位。孙太后是否事前预闻，史载不一，不能当作确定事实。可以确定的是，英宗复辟需要她的太后身份与旧合法性作背书。政变成功后，景泰旧臣被清算，于谦被杀。孙太后对于谦之死“嗟悼累日”的记载，使她在这场复辟中的位置更复杂：她既是英宗复位的名分来源，也不是所有清算决定的执行者。"
      },
      {
        year: "1457—1462",
        title: "晚年的两次皇帝",
        text: "天顺年间，孙太后亲眼看见儿子重返御座，也看见景泰帝被废、于谦被杀、夺门功臣互相倾轧。她死于天顺六年。她一生跨越宣德、正统、景泰、天顺四朝，最重要的决定发生在土木之变后的数日：把监国与皇位交给郕王，保住了北京，却也为七年的名分战争埋下起点。"
      }
    ],
    shi_heng: [
      {
        year: "十五世纪前期",
        title: "边将与京营旧勋",
        text: "石亨出身军伍，长期在北方边镇与京营系统任职，熟悉骑兵、城门与营伍调度。土木之变前，他已在军中积累资历，但不是决定朝政的文臣。对这样的武将而言，战争既是职责，也是获取兵柄与封赏的通道；土木堡的溃败把他从旧体系里抛回京城，也给了他重新被任用的机会。"
      },
      {
        year: "1449",
        title: "从溃军到德胜门",
        text: "石亨自土木前线溃回，被于谦荐为总兵官，戴罪领京营。北京保卫战中，他守德胜门，与神机营配合，将瓦剌骑兵诱入空舍旁，以火铳突然射击，也先弟孛罗等中炮死。战后他因守城有功，重新进入京营核心。此时的他与于谦是共同守城的同袍，双方的分歧尚未变成生死之争。"
      },
      {
        year: "1450—1457",
        title: "兵柄、名分与积怨",
        text: "景泰年间，于谦整编团营、核军实、分守九边，旧勋的兵柄受到压缩。石亨手握京营门钥，却并不满足于只做执行者。英宗幽居南宫、储位反复，使朝臣必须选择站在哪一条合法性上。对石亨而言，拥立一个被幽禁的前皇帝，比继续等待病重的景泰帝更能一次性换取功勋；夺门不是偶然的夜袭，而是兵权与名分交易的结果。"
      },
      {
        year: "1457",
        title: "夺门封忠国公",
        text: "景泰八年正月，石亨与徐有贞、曹吉祥率兵破南宫，迎英宗复位。政变成功后，石亨封忠国公，掌京营，成为复辟朝廷最有权势的功臣之一。他与徐有贞、曹吉祥共同推动对于谦的清算，把守城时的同袍变成复辟合法性的祭品。夺门之功迅速变成新的政治债务：谁掌握门钥，谁就再次成为皇帝必须防范的人。"
      },
      {
        year: "1458—1460",
        title: "功高、猜忌与败死",
        text: "石亨在天顺初年广树党羽、干预人事，权势引起英宗与李贤等人的警惕。1460年，他以谋反下狱，瘐死狱中。夺门使他从一个戴罪守城的将领变成国公，也使他在四年内走完了从功臣到逆臣的路径。他的死没有废掉夺门政治，只证明复辟者可以用同一套门钥逻辑清算另一个功臣。"
      }
    ],
    xu_youzhen: [
      {
        year: "1407—1449",
        title: "翰林侍讲与星象之议",
        text: "徐有贞原名徐珵，宣德、正统间在翰林系统任职，熟悉经史、天象与朝仪。土木之变后，京城最需要的是兵、粮和守城决断，他却以星象变化倡议南迁。这个主张并非单纯怯战，而是把保存朝廷机构放在守住北京之前；但在京营尽失、皇帝被俘的时刻，一旦南迁，北方防线与人心就很难收回。"
      },
      {
        year: "1449 · 八月",
        title: "被于谦斥退",
        text: "朝议南迁时，于谦力斥倡议者，甚至请求斩首以定守城之志。孙太后与郕王最终选择固守，徐珵的政治判断被否定。此后他长期不得志，改名有贞，试图摆脱旧名声。南迁之争没有结束他的仕途，却给了他一个必须翻盘的动机：只要景泰朝的守城合法性仍在，他的政治失败就会被反复提起。"
      },
      {
        year: "1450—1457",
        title: "等待一次名分反转",
        text: "景泰年间，徐有贞在翰林与言路之间寻找机会。英宗居南宫、景泰帝病重、储位空缺，使“迎复”成为可以一次性改变所有人位置的政治工程。徐有贞擅长把星象、天命与宫廷行动组织成一套说法，为夺门提供名分解释。他与石亨、曹吉祥的分工很清楚：石亨掌兵与门钥，曹吉祥通内廷，徐有贞负责把一场夜袭说成天命所归。"
      },
      {
        year: "1457 · 正月",
        title: "夺门谋主与于谦之死",
        text: "夺门之夜，徐有贞参与策划并随英宗入奉天殿。复辟后，他入阁掌机务，成为清算景泰旧臣的关键人物。于谦被捕后，朝议找不到实罪，徐有贞以“不杀则此举无名”推动定谳，最终以“意欲迎立外藩”处死于谦。对他来说，于谦不只是政敌，更是夺门合法性的反证：救国者若无罪，复辟者就必须解释自己为何夺门。"
      },
      {
        year: "1457—1472",
        title: "功臣集团的再分裂",
        text: "徐有贞入阁后与石亨、曹吉祥争权，不久被排挤贬谪。夺门集团没有因为共同拥立英宗而稳定，反而迅速沿着兵权、内廷与阁权分裂。徐有贞晚年获释归乡，1472年卒。他留下的不是一套治国方案，而是一种政变话术：先制造名分危机，再把清算包装成恢复秩序。"
      }
    ],
    cao_jixiang: [
      {
        year: "十五世纪前期",
        title: "内廷宦官的网络",
        text: "曹吉祥早年入内廷，熟悉宫中门禁、传旨与内官系统。与王振掌司礼监、直接压过外廷不同，曹吉祥的力量更多来自内廷关系与皇帝身边的信息通道。土木之变后，宦官集团遭到清算，但内廷并不会因此消失；只要皇帝仍需要一批不属于外朝的近侍，新的曹吉祥就会从旧网络的缝隙里长出来。"
      },
      {
        year: "1457 · 正月",
        title: "夺门的内应",
        text: "石亨掌京营门钥，徐有贞负责谋议，曹吉祥则以内廷身份接应。夺门之夜，几人率兵破南宫，迎英宗至奉天殿。政变成功后，曹吉祥因功总督京营，宦官再次直接进入军事系统。土木之变后本应被修补的宦官预政缺口，反而在复辟奖赏中被重新打开。"
      },
      {
        year: "1457—1460",
        title: "京营与内廷的双重权力",
        text: "曹吉祥与石亨共同把持夺门后的军政人事，封赏、升黜与京营调动都受其影响。英宗需要功臣支持复辟，却又不能允许另一组人复制王振式的权力。石亨1460年败死后，曹吉祥成为朝廷最需要处理的内廷势力。他的嗣子曹钦掌兵，使宦官家族与京营武人进一步结合。"
      },
      {
        year: "1461",
        title: "曹钦之乱与败亡",
        text: "天顺五年，曹钦因恐惧被清算发动兵变，攻宫门、焚宅第，事败后投井死。曹吉祥随后被处死，党羽遭到大清洗。夺门集团至此全部崩塌：石亨瘐死、曹吉祥伏诛、徐有贞贬谪。英宗用四年时间清掉了帮他复辟的人，却没有恢复于谦所建立的团营与景泰朝边备。"
      }
    ],
    qian_huanghou: [
      {
        year: "1426—1442",
        title: "进入东宫",
        text: "钱氏出身武勋家庭，正统七年被册为英宗皇后。她与英宗没有留下嫡子，这在以继承为核心的宫廷里始终是一层隐忧。正统初年的她并不直接参与朝政，主要身份是皇后与后宫秩序的一部分；真正把她推到历史前景的，是土木之变后皇帝被俘、宫廷必须承受长期不确定性的那几年。"
      },
      {
        year: "1449—1450",
        title: "皇帝被俘后的宫廷",
        text: "英宗被俘后，钱皇后在后宫忧思成疾，史载她昼夜哭泣、祈求皇帝归来，身体因此受损。景泰帝即位后，英宗被遥尊为太上皇，钱氏的身份也随之悬空。也先送还英宗时，景泰朝只允简礼迎接；钱皇后从一国之母变成南宫名分的一部分，宫廷礼仪不再能为她提供实际保护。"
      },
      {
        year: "1450—1457",
        title: "南宫岁月",
        text: "英宗居南宫，门禁严、供给裁减。史载钱皇后以针绣补贴衣食，与英宗共同度过被防范的七年。她在这一阶段的角色不是政治决策者，而是南宫生活能够继续的具体承担者。景泰易储后，英宗一系的名分更加危险；钱皇后没有子嗣，无法用太子之位为自己和英宗争取新的合法性。"
      },
      {
        year: "1457—1468",
        title: "复辟之后",
        text: "夺门后英宗复位，钱皇后重新成为皇后，但与周贵妃及太子的关系并不平顺。英宗晚年遗诏罢宫妃殉葬，是明代宫廷制度的一次重要转折；钱皇后在此后以太后身份继续生活，1468年去世。她的一生被土木之变切成两段：前一段是正常皇后，后一段是用身体与日常支撑一个失去权力的皇帝。"
      }
    ],
    zhu_jianshen: [
      {
        year: "1447—1449",
        title: "土木之变中的幼子",
        text: "正统十二年生，为英宗长子。土木之变发生时年仅两岁，父亲被俘，叔父监国并即位。国难把婴儿推入储位政治：景泰帝需要证明自己的皇位可以传子，英宗一系则需要保住太子名分。朱见深的童年从一开始就不是普通宗室童年，而是两条皇位继承线的交界。"
      },
      {
        year: "1452—1457",
        title: "被废的沂王",
        text: "景泰三年，景泰帝废朱见深为沂王，改立己子朱见济。诏书把监国时的权宜改成世系，朱见深从太子变成必须被淡化的人。朱见济夭折后，储位复空，请复沂王的朝臣遭杖谪。朱见深在废立之间长大，口吃寡言，对宫廷政治的安全感极低；这种经历影响了他后来对身边近侍与内廷的依赖。"
      },
      {
        year: "1457—1464",
        title: "复立与等待",
        text: "夺门后英宗复位，朱见深重新被立为太子。父亲晚年清算景泰旧臣、处理石亨与曹吉祥，他在东宫旁观了复辟政治如何反噬自己的功臣。1464年英宗崩，朱见深即位，改元成化。他接手的是一个被复辟与清算撕裂过的朝廷，也拥有一次重新定义景泰、于谦与南宫旧账的机会。"
      },
      {
        year: "1464—1487",
        title: "成化初年的修补",
        text: "成化初年，他为于谦平反、追复景泰帝号，试图把正统、景泰、天顺三朝的名分重新接起来；又抚治荆襄流民、设郧阳府，倚李贤、商辂等处理朝政。万贵妃与汪直则代表另一条路径：皇帝把信任交给身边人，绕过外朝与三法司。1477年设西厂，厂卫与传奉官成为常例，党争从公开朝议转入内廷暗斗。"
      },
      {
        year: "1487",
        title: "宽政与积弊并存",
        text: "成化二十三年万贵妃死，朱见深同年病逝。他留下的朝廷既有为旧案平反的宽政，也有皇庄、传奉、厂卫制度化后的冗费与人事混乱。童年在储位上的反复，使他既想修补父辈的合法性创伤，又习惯用私人信任替代制度约束。下一集“西厂与流民”，正是从他这套统治方式里展开。"
      }
    ],
    hu_ying: [
      {
        year: "1375—1400",
        title: "建文进士",
        text: "洪武八年生，建文二年成进士，授兵科给事中。胡濙成长于明初制度还在成形的年代，熟悉六部文书、礼仪与地方奏报。他不是以军功或党争起家，而是以长期任职、熟悉典章和谨慎执行进入朝廷核心。这样的官僚在危机中往往不显眼，却承担着把政治决定翻译成礼仪与文书的实际工作。"
      },
      {
        year: "永乐—宣德",
        title: "寻找建文帝的长期差事",
        text: "永乐年间，胡濙奉命长期巡行各地，暗访建文帝下落，前后十余年。这个任务本身就是永乐合法性焦虑的影子：皇帝已经坐稳北京，却仍需要确认南京旧君是否真的消失。胡濙回朝后的密奏内容史载不详；永乐帝此后不再大举追索，但建文帝的生死并未由公开文书确证。他由此获得一种特殊政治资本：接近过朝廷最不愿公开的疑案，也懂得把它收在文书里。"
      },
      {
        year: "正统年间",
        title: "礼部尚书与六朝老臣",
        text: "正统间胡濙任礼部尚书，历事多朝，熟悉朝贡、册封、迎驾与仪注。土木之变后，北京需要同时处理军事守城和名分安排；礼部的工作看似只是仪式，实际决定谁能以什么身份出现在城门、宫殿和朝会上。胡濙的价值在于把紧急政治决定变成可执行的礼制程序，使新君与旧君都能暂时被安置在制度语言里。"
      },
      {
        year: "1449—1450",
        title: "守城与迎复的仪注",
        text: "北京保卫战期间，胡濙在朝中参与守城与朝仪事务。也先送还英宗时，景泰帝只允许简办迎复，礼部必须把“太上皇归国”处理成既不能抬高声势、也不能公开否认的名分。胡濙正是在这种矛盾的礼仪中工作：他既不掌兵，也不决定皇位，却负责让每一次迎驾、朝见和诏令都显得合乎制度。"
      },
      {
        year: "1457—1463",
        title: "夺门后的老臣",
        text: "夺门后英宗复辟，景泰旧臣被清算，胡濙作为历事六朝的老臣继续在朝。天顺年间他年老致仕，1463年卒。胡濙的一生没有于谦那样的英雄时刻，却展示了另一类历史人物：在皇位多次转换、名分不断改写时，制度要靠一批熟悉文书与礼仪的人维持连续性。他的详细价值，正在于让我们看见“国家”并不只由皇帝和将军组成。"
      }
    ]
  };

  const EVENT_FALLBACK = {
    e1449_gonggong: { title: "贡马两千与一场绝婚：也先翻脸", date: "1449.7", place: "大同、北京会同馆", text: "也先以贡马与婚约受挫为名，七月分道入寇。王振劝英宗亲征，两日集京营二十万，粮草甲仗未齐。" },
    e1449_tumu: { title: "土木堡：二十万人停在没有水的地方", date: "1449.8", place: "土木堡", text: "英宗亲征军在土木堡被也先追及。移营失水，军乱，京营精锐尽没，英宗被俘。" },
    e1449_wangzhen_si: { title: "樊忠一棰：王振死于乱军", date: "1449.8", place: "土木堡", text: "王振在溃阵中被杀。其家随后被籍没，党羽也遭清算。皇帝仍在也先营中，京城无主。" },
    e1449_dingce: { title: "孙太后定策：监国、兵部与不许南迁", date: "1449.9", place: "北京奉天门", text: "徐珵倡议南迁，于谦力斥，孙太后与郕王定守城之策。郕王监国，群臣三请后即位，遥尊英宗为太上皇。" },
    e1449_beijing: { title: "于谦闭九门：把胜负押在城外", date: "1449.10", place: "北京九门", text: "于谦尽闭九门，列阵城外，令通州仓粮尽数运入京城，以军法约束退者，把残兵与城防重排成一道防线。" },
    e1449_weicheng: { title: "德胜门外的五日：也先退兵", date: "1449.10", place: "北京德胜门、西直门外", text: "石亨诱敌入空舍，神机营火铳齐发。也先数日不克，闻勤王军抵近，恐归路被截，拔营北遁。" },
    e1450_nangong: { title: "太上皇归国，住进南宫", date: "1450.8", place: "北京南宫", text: "也先送还英宗，景泰帝只许简办迎复。英宗居南宫，不朝会、不宴群臣，宫门锁钥归内官。" },
    e1452_yichu: { title: "景泰易储：把侄子换成儿子", date: "1452.5", place: "北京奉天门、东宫", text: "景泰帝废英宗子朱见深，立己子朱见济为太子。储位由此从英宗一系被强行转出，朝臣进退随之分裂。" },
    e1455_yexian_si: { title: "也先之死：漠北重新碎掉", date: "1455", place: "漠北瓦剌营地", text: "也先自立可汗后与部属相攻，败走后被杀。瓦剌分裂，北边压力暂减，朝堂转而清算南宫与储位。" },
    e1457_duomen: { title: "夺门：一夜之间换回一个皇帝", date: "1457.1", place: "北京南宫、奉天殿", text: "石亨、徐有贞、曹吉祥趁景泰帝病重，率兵破南宫门，迎英宗复辟。夜半之后，年号与御座同时换人。" },
    e1457_yuqian: { title: "天顺元年，于谦死于「意欲」", date: "1457.1", place: "北京诏狱、崇文门外", text: "于谦与王文下狱，罪名“意欲迎立外藩”。复辟第六日，于谦被杀于崇文门外，籍没家无余资。" },
    e1457_jingtai_si: { title: "郕王薨于西内", date: "1457.2", place: "北京西内", text: "被废的景泰帝在夺门后不久薨于西内。官书只记郕王薨，死因有不同说法，史料存疑。" }
  };

  const ICONS = {
    film: '<svg viewBox="0 0 24 24" aria-hidden="true"><rect x="3" y="4" width="18" height="16" rx="2"/><path d="M7 4v16M17 4v16M3 9h4M3 15h4M17 9h4M17 15h4"/></svg>',
    list: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M8 6h12M8 12h12M8 18h12"/><path d="M4 6h.01M4 12h.01M4 18h.01" stroke-width="2.5"/></svg>',
    people: '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="9" cy="8" r="3"/><path d="M3.5 19c.8-3.4 2.7-5 5.5-5s4.7 1.6 5.5 5"/><circle cx="17" cy="9" r="2.2"/><path d="M16 14c2.5 0 4 1.4 4.5 4"/></svg>',
    atlas: '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="8.5"/><path d="M3.8 12h16.4M12 3.5c2.2 2.4 3.3 5.2 3.3 8.5S14.2 18.1 12 20.5C9.8 18.1 8.7 15.3 8.7 12S9.8 5.9 12 3.5Z"/></svg>',
    arrow: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M9 5l7 7-7 7"/></svg>',
    left: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M15 5l-7 7 7 7"/></svg>',
    close: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6 6l12 12M18 6L6 18"/></svg>',
    info: '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="M12 10.5V17M12 7h.01"/></svg>',
    graph: '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="6" cy="12" r="2.5"/><circle cx="18" cy="6" r="2.5"/><circle cx="18" cy="18" r="2.5"/><path d="M8.3 10.9l7.4-3.8M8.3 13.1l7.4 3.8"/></svg>',
    map: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 6.5l5-2.2 6 2.2 5-2.2v13.2l-5 2.2-6-2.2-5 2.2V6.5Z"/><path d="M9 4.3v13.2M15 6.5v13.2"/></svg>',
    search: '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="10.8" cy="10.8" r="6.3"/><path d="M15.5 15.5L20 20"/></svg>'
  };

  const els = {
    app: document.getElementById("app"),
    topbar: document.getElementById("topbar"),
    content: document.getElementById("content"),
    tabbar: document.getElementById("tabbar"),
    progress: document.getElementById("globalProgress"),
    dock: document.getElementById("readingDock"),
    overlay: document.getElementById("overlayRoot"),
    toast: document.getElementById("toast"),
    routeStatus: document.getElementById("routeStatus"),
    statusTime: document.getElementById("statusTime")
  };

  const state = {
    route: parseRoute(location.hash),
    sheetStack: [],
    atlas: null,
    activeScene: 0,
    scrollPositions: new Map(),
    scrollFrame: 0,
    saveTimer: 0,
    loading: true
  };

  let readingProgress = loadProgress();

  function parseRoute(hash) {
    const clean = String(hash || "").replace(/^#\/?/, "");
    const [name = "home", param = ""] = clean.split("/");
    if (name === "reader") {
      const scene = Math.max(0, Math.min(SCENES.length - 1, Number(param || 0)));
      return { name: "reader", scene };
    }
    if (["home", "episode", "people", "atlas"].includes(name)) return { name };
    return { name: "home" };
  }

  function routeHash(route) {
    if (route.name === "reader") return `#reader/${route.scene || 0}`;
    return `#${route.name}`;
  }

  function routeKey(route) {
    return route.name === "reader" ? `reader:${route.scene || 0}` : route.name;
  }

  function loadProgress() {
    try {
      const saved = JSON.parse(localStorage.getItem(STORAGE_KEY) || "{}");
      return {
        episode: saved.episode || EPISODE_ID,
        scene: Math.max(0, Math.min(SCENES.length - 1, Number(saved.scene) || 0)),
        ratio: Math.max(0, Math.min(1, Number(saved.ratio) || 0)),
        total: Math.max(0, Math.min(1, Number(saved.total) || 0)),
        updatedAt: saved.updatedAt || null
      };
    } catch {
      return { episode: EPISODE_ID, scene: 0, ratio: 0, total: 0, updatedAt: null };
    }
  }

  function saveProgress() {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(readingProgress));
    } catch {
      // Reading still works when storage is unavailable.
    }
  }

  function escapeHtml(value) {
    return String(value ?? "")
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;")
      .replace(/'/g, "&#39;");
  }

  function personById(id) {
    const fromAtlas = state.atlas?.people?.find((person) => person.id === id);
    if (!fromAtlas && !PERSON_FALLBACK[id]) return null;
    const merged = { ...(PERSON_FALLBACK[id] || {}), ...(fromAtlas || {}), id };
    if ((!Array.isArray(merged.stages) || !merged.stages.length) && PERSON_STAGE_DOSSIERS[id]) {
      merged.stages = PERSON_STAGE_DOSSIERS[id];
    }
    return merged;
  }

  function eventById(id) {
    const fromAtlas = state.atlas?.events?.find((event) => event.id === id);
    const event = { ...(EVENT_FALLBACK[id] || {}), ...(fromAtlas || {}), id };
    event.date = event.date || event.time?.display || (event.year ? String(event.year) : "");
    return event;
  }

  function sourceLabel() {
    const sourceMap = new Map((state.atlas?.sources || []).map((source) => [source.id, source]));
    const primary = sourceMap.get("mingshi");
    const secondary = sourceMap.get("mingshilu");
    const names = [primary?.title, secondary?.title].filter(Boolean);
    return names.length
      ? `${names.join("、")}｜卷次、篇目与页码待史料校录`
      : "《明史》《明实录》书目级引用｜卷次、篇目与页码待史料校录";
  }

  function initialOf(name) {
    return String(name || "史").slice(-1);
  }

  function shortText(value, max = 34) {
    const text = String(value || "").replace(/\s+/g, " ").trim();
    return text.length > max ? `${text.slice(0, max)}…` : text;
  }

  function formatResume() {
    return `第${SCENES[readingProgress.scene].no}场 · ${SCENES[readingProgress.scene].title}`;
  }

  function splitParagraphs(text, target = 165) {
    const source = String(text || "").trim();
    if (!source) return [];
    const sentences = source.match(/[^。！？]+[。！？]?/g) || [source];
    const paragraphs = [];
    let current = "";
    for (const sentence of sentences) {
      if (current.length && current.length + sentence.length > target) {
        paragraphs.push(current);
        current = sentence;
      } else {
        current += sentence;
      }
    }
    if (current) paragraphs.push(current);
    return paragraphs;
  }

  function cityMapSvg() {
    const gates = [
      ["德胜门", 194, 104],
      ["安定门", 248, 104],
      ["东直门", 302, 160],
      ["朝阳门", 302, 220],
      ["崇文门", 262, 288],
      ["正阳门", 208, 308],
      ["宣武门", 150, 286],
      ["阜成门", 112, 220],
      ["西直门", 112, 160]
    ];
    const labels = gates.map(([label, x, y], index) => {
      const highlighted = label === "德胜门" || label === "西直门";
      const side = x > 220 ? 10 : -8;
      return `
        <circle cx="${x}" cy="${y}" r="${highlighted ? 5 : 3}" fill="${highlighted ? "#70baa8" : "#766c60"}"/>
        <text class="${highlighted ? "accent" : ""}" x="${x + side}" y="${y + 17}" text-anchor="${side > 0 ? "start" : "end"}">${label}</text>
      `;
    }).join("");
    return `
      <svg class="film-card-map" viewBox="0 0 393 454" role="img" aria-label="北京九门叙事示意图，德胜门与西直门为北京保卫战主要交战线">
        <rect width="393" height="454" fill="#11100e"/>
        <g opacity=".48" stroke="#443b31" fill="none" stroke-width="1">
          <path d="M65 64H328V348H65z"/>
          <path d="M65 104H328M65 160H328M65 220H328M65 288H328"/>
          <path d="M112 64V348M164 64V348M208 64V348M262 64V348M302 64V348"/>
        </g>
        <g opacity=".72" fill="none" stroke="#766c60" stroke-width="2">
          <rect x="177" y="164" width="62" height="82" rx="2"/>
          <path d="M65 64H328V348H65z" stroke="#9a8c7a" stroke-width="2.5"/>
          <path d="M177 164H239V246H177z" stroke="#b0a18e"/>
        </g>
        <path d="M265 14C261 58 232 70 206 99C188 120 191 139 194 160" fill="none" stroke="#70baa8" stroke-width="3" stroke-dasharray="5 7"/>
        <path d="M194 160C166 190 119 190 112 220" fill="none" stroke="#70baa8" stroke-width="2" opacity=".8"/>
        <g fill="#b3aa9c">
          ${labels}
        </g>
        <g fill="#aaa294" font-size="11" font-family="PingFang SC, sans-serif">
          <text x="184" y="203">皇城</text>
          <text x="281" y="30">北</text>
          <path d="M285 51l-6-11 12 0z" fill="#766c60"/>
          <text x="302" y="421">叙事示意</text>
        </g>
      </svg>
    `;
  }

  function brandTopbar() {
    return `
      <div class="brand">
        <img src="${APP_ICON}" alt="">
        <div class="brand-copy">
          <b>大明王朝</b>
          <span>电影化阅读</span>
        </div>
      </div>
      <div class="topbar-spacer"></div>
      <button class="icon-button" type="button" data-action="toast" data-message="搜索会在全量原型里接入：人物、事件、地点、史料" aria-label="搜索">
        ${ICONS.search}
      </button>
    `;
  }

  function routeTitle(name) {
    return {
      home: "放映厅",
      episode: "第三幕 · EP.09",
      people: "在场人物",
      atlas: "地理与人心"
    }[name] || "大明王朝";
  }

  function renderTopbar() {
    if (state.route.name === "home") {
      els.topbar.innerHTML = brandTopbar();
      return;
    }
    if (state.route.name === "reader") {
      els.topbar.innerHTML = `
        <button class="icon-button" type="button" data-action="back-from-reader" aria-label="返回集页">${ICONS.left}</button>
        <div class="topbar-title">
          <span>第三幕 · EP.09</span>
          <b>九门之外</b>
        </div>
        <span class="topbar-meta" id="readerPercent">${Math.round(readingProgress.total * 100)}%</span>
        <button class="icon-button" type="button" data-action="open-map" aria-label="查看北京九门地图">${ICONS.map}</button>
        <button class="icon-button" type="button" data-action="open-relations" aria-label="查看人物关系">${ICONS.graph}</button>
      `;
      return;
    }
    const backAction = state.route.name === "episode" ? "back-home" : "back-home";
    els.topbar.innerHTML = `
      <button class="icon-button" type="button" data-action="${backAction}" aria-label="返回首页">${ICONS.left}</button>
      <div class="topbar-title">
        <span>五日一镜 · 全部为史实锚点</span>
        <b>${routeTitle(state.route.name)}</b>
      </div>
      <span class="topbar-meta">第三幕</span>
      <button class="icon-button" type="button" data-action="toast" data-message="这一页只保留观看、回看、查人三个动作" aria-label="更多说明">${ICONS.info}</button>
    `;
  }

  function renderTabs() {
    const items = [
      ["home", "放映", ICONS.film],
      ["episode", "篇目", ICONS.list],
      ["people", "人物", ICONS.people],
      ["atlas", "全图", ICONS.atlas]
    ];
    els.tabbar.innerHTML = items.map(([name, label, icon]) => `
      <button class="tab ${state.route.name === name ? "active" : ""}" type="button" data-route="${name}" aria-current="${state.route.name === name ? "page" : "false"}">
        ${icon}<span>${label}</span>
      </button>
    `).join("");
  }

  function renderHome() {
    const resumeScene = SCENES[readingProgress.scene];
    const episode = state.atlas?.chapters?.[8];
    return `
      <section class="page home-page">
        <header class="home-lead">
          <div>
            <h1>从第三幕继续</h1>
            <p>一部可以暂停、回看、查人的明代长片。</p>
          </div>
          <div class="home-count">五幕<br>二十集</div>
        </header>

        <article class="film-card">
          ${cityMapSvg()}
          <div class="film-meta">
            <span>第三幕 · 土木之变</span>
            <strong>EP.09</strong>
          </div>
          <div class="film-stamp" aria-hidden="true">城在<br>君外</div>
          <div class="film-copy">
            <p class="film-years">1449—1457</p>
            <h2>九门之外</h2>
            <p>城在，君可另立；城破，君亦不存。</p>
          </div>
        </article>

        <button class="primary-action" type="button" data-action="resume">
          <span>继续放映<small>上次看到 ${escapeHtml(formatResume())}</small></span>
          ${ICONS.arrow}
        </button>
        <button class="quiet-action" type="button" data-route="episode">看完整篇目与九场</button>

        <section class="act-strip" aria-label="五幕结构">
          <h2 class="section-heading">全片结构</h2>
          <div class="acts">
            <button class="act" type="button" data-action="toast" data-message="第一幕：开国与制度"><b>开国</b><span>1368—1398</span></button>
            <button class="act" type="button" data-action="toast" data-message="第二幕：内廷与外廷"><b>改制</b><span>1399—1435</span></button>
            <button class="act active" type="button" data-route="episode"><b>土木</b><span>1449—1457</span></button>
            <button class="act" type="button" data-action="toast" data-message="第四幕：银、边、党"><b>换轨</b><span>1465—1566</span></button>
            <button class="act" type="button" data-action="toast" data-message="第五幕：加派与煤山"><b>崩塌</b><span>1567—1644</span></button>
          </div>
        </section>

        <section class="home-question">
          <span>这一集只问一件事</span>
          <p>危机来临时，谁有权替一座城决定存亡；危机过去后，谁又负责为这个决定付账？</p>
        </section>

        <div class="facts" aria-label="本集规模">
          <div class="fact"><b>9</b><span>场</span></div>
          <div class="fact"><b>12</b><span>史实节点</span></div>
          <div class="fact"><b>15</b><span>分钟</span></div>
        </div>
      </section>
    `;
  }

  function renderEpisode() {
    const episode = state.atlas?.chapters?.[8];
    const savedHere = readingProgress.episode === EPISODE_ID;
    const actionText = savedHere ? `继续第${SCENES[readingProgress.scene].no}场` : "从第一场开始";
    return `
      <section class="page episode-page">
        <header class="episode-head">
          <div class="episode-meta"><span>第三幕 · 土木之变</span><span>EP.09 / 20</span></div>
          <h1>九门之外</h1>
          <p class="episode-hook">${escapeHtml(episode?.hook || "城还在，皇帝已经不是答案。")}</p>
          <div class="episode-actions">
            <button class="primary-action" type="button" data-action="${savedHere ? "resume" : "start-episode"}">
              <span>${actionText}<small>${savedHere ? escapeHtml(formatResume()) : "城在，君可另立；城破，君亦不存。"}</small></span>
              ${ICONS.arrow}
            </button>
            <button class="round-secondary" type="button" data-action="open-relations" aria-label="查看本集人物关系">${ICONS.graph}</button>
          </div>
        </header>

        <section class="scene-index" aria-labelledby="sceneIndexTitle">
          <h2 class="section-heading" id="sceneIndexTitle">九场 · 一集一问题</h2>
          <div>
            ${SCENES.map((scene, index) => `
              <button class="scene-row" type="button" data-action="open-scene" data-scene="${index}">
                <span class="scene-no">${scene.no}</span>
                <span class="scene-copy"><b>${escapeHtml(scene.title)}</b><span>${escapeHtml(scene.question)}</span></span>
                <span class="scene-time">${scene.duration}分钟</span>
              </button>
            `).join("")}
          </div>
        </section>

        <section class="cast-block">
          <h2 class="section-heading">本集在场</h2>
          <div class="cast-strip">
            ${EPISODE_PEOPLE.map((id) => {
              const person = personById(id);
              return `
                <button class="cast-chip" type="button" data-action="open-person" data-person="${id}">
                  <span class="cast-initial">${initialOf(person?.name)}</span>
                  <b>${escapeHtml(person?.name || id)}</b>
                  <span>${escapeHtml(shortText(person?.role || "史料人物", 10))}</span>
                </button>
              `;
            }).join("")}
          </div>
        </section>

        <div class="utility-grid">
          <button class="utility-button" type="button" data-action="open-map">${ICONS.map}<span>为什么是北京：打开九门示意图</span></button>
          <button class="utility-button" type="button" data-action="open-relations">${ICONS.graph}<span>谁在推他：只看六条直接关系</span></button>
        </div>
      </section>
    `;
  }

  function renderEventReading(eventId) {
    const event = eventById(eventId);
    const people = (event.people || []).map((id) => PERSON_FALLBACK[id]?.name || id).filter(Boolean);
    const facts = [
      event.place ? `地点 · ${event.place}` : "",
      event.date ? `史料时间 · ${event.date}` : "",
      people.length ? `在场 · ${people.slice(0, 3).join("、")}` : ""
    ].filter(Boolean);
    const paragraphs = splitParagraphs(event.text || "史料正文尚在载入。");
    return `
      <article class="story-event">
        <button class="event-meta-button" type="button" data-action="open-event" data-event="${eventId}">
          <span>${escapeHtml([event.date, event.title].filter(Boolean).join(" · ") || eventId)}</span>
          ${ICONS.info}
        </button>
        ${paragraphs.map((paragraph) => `<p>${escapeHtml(paragraph)}</p>`).join("")}
        <div class="event-facts">
          ${facts.map((fact) => `<span class="event-fact">${escapeHtml(fact)}</span>`).join("")}
        </div>
      </article>
    `;
  }

  function renderScene(scene, index) {
    const next = SCENES[index + 1];
    return `
      <section class="scene" id="scene-${index}" data-scene-index="${index}">
        <header class="scene-header">
          <div class="scene-heading-row">
            <div class="scene-marker">
              <b>第${scene.no}场</b>
              <span>${escapeHtml(scene.date)}</span>
            </div>
            <h2>${escapeHtml(scene.title)}</h2>
          </div>
          <p class="scene-question">${escapeHtml(scene.question)}</p>
          <div class="scene-cast" aria-label="本场人物">
            ${scene.cast.map((id) => {
              const person = personById(id);
              return `<button class="person-pill" type="button" data-action="open-person" data-person="${id}">${escapeHtml(person?.name || id)}</button>`;
            }).join("")}
          </div>
        </header>
        <div class="reading-body">
          <p class="reading-lede">${escapeHtml(scene.lede)}</p>
          ${scene.eventIds.map(renderEventReading).join("")}
          <aside class="scene-ledger">
            <span>这一幕的代价</span>
            <p>${escapeHtml(scene.cost)}</p>
          </aside>
          <p class="scene-hook">${escapeHtml(scene.hook)}</p>
          <button class="scene-next" type="button" data-action="${next ? "next-scene" : "finish-episode"}" data-scene="${index + 1}">
            <span>${next ? "下一场" : "回到集页"}<b>${escapeHtml(next?.title || "片尾结账")}</b></span>
            ${ICONS.arrow}
          </button>
        </div>
      </section>
    `;
  }

  function renderReader() {
    return `
      <div class="reader-page">
        <header class="reader-opening">
          <div class="episode-meta"><span>第三幕 · 土木之变</span><span>EP.09</span></div>
          <h1>九门之外</h1>
          <p>城在，君可另立；城破，君亦不存。向下读，人物和史实只在需要时展开。</p>
          <div class="opening-metrics">
            <span class="metric-tag">9场</span>
            <span class="metric-tag">12个史实节点</span>
            <span class="metric-tag">约15分钟</span>
          </div>
        </header>
        ${SCENES.map(renderScene).join("")}
        <footer class="reader-footer">
          <span class="ending-label">片尾结账</span>
          <h2>谁赢了，谁付账，下一集谁登场</h2>
          <p>朱祁镇重回御座，石亨、曹吉祥、徐有贞借夺门封功；于谦死了，团营与景泰朝整饬京营的办法也一并被拆回。下一集，朝廷将在“西厂与流民”里继续为这笔复辟之功付账。</p>
          <button class="next-episode" type="button" data-action="next-episode-teaser">
            <span><small>第三幕之后 · 下一集预告</small><b>西厂与流民</b></span>
            ${ICONS.arrow}
          </button>
        </footer>
      </div>
    `;
  }

  function renderPeople() {
    return `
      <section class="page people-page">
        <h1>在场的人</h1>
        <p class="page-intro">先看作决定的人，再看被决定的人。每个人物卡都会直达完整详传、人生阶段与史实事件。</p>
        <div class="people-list">
          ${EPISODE_PEOPLE.map((id) => {
            const person = personById(id);
            return `
              <button class="person-row" type="button" data-action="open-person" data-person="${id}">
                <span class="person-seal">${initialOf(person?.name)}</span>
                <span><b>${escapeHtml(person?.name || id)}</b><span>${escapeHtml(person?.arc || person?.role || "史料人物")}</span></span>
                <em>${escapeHtml(person?.years || "")}</em>
              </button>
            `;
          }).join("")}
        </div>
      </section>
    `;
  }

  function atlasTimelineSvg() {
    const points = [
      ["1449", 55, "土木"],
      ["1450", 128, "南宫"],
      ["1452", 201, "易储"],
      ["1455", 274, "也先死"],
      ["1457", 347, "夺门"]
    ];
    return `
      <svg class="atlas-svg" viewBox="0 0 380 120" role="img" aria-label="九门之外从土木之变到夺门的五年时间线">
        <path d="M28 52H352" stroke="#493f34" stroke-width="2"/>
        ${points.map(([year, x, label], index) => `
          <circle cx="${x}" cy="52" r="${index === 4 ? 5 : 3}" fill="${index === 4 ? "#70baa8" : "#8b8174"}"/>
          <text x="${x}" y="35" text-anchor="middle">${year}</text>
          <text class="${index === 4 ? "accent" : ""}" x="${x}" y="75" text-anchor="middle">${label}</text>
        `).join("")}
        <path d="M55 94H347" stroke="#302a23"/>
        <text x="55" y="109">土木之变</text>
        <text x="347" y="109" text-anchor="end">于谦之死</text>
      </svg>
    `;
  }

  function renderAtlas() {
    return `
      <section class="page atlas-page">
        <h1>一集的地理与人心</h1>
        <p class="page-intro">这一页不展开 208 人全图，只回答 E09 的两个问题：为什么所有决定都绕不过九门，谁在推着于谦走向西市。</p>
        <div class="atlas-timeline">
          ${atlasTimelineSvg()}
          <p class="atlas-note">时间为史料工作日期；同一场域内的事件按叙事顺序排列，不表示精确到日的先后。</p>
        </div>
        <div class="atlas-actions">
          <button class="utility-button" type="button" data-action="open-map">${ICONS.map}<span>北京九门与瓦剌来路</span></button>
          <button class="utility-button" type="button" data-action="open-relations">${ICONS.graph}<span>于谦的六条直接关系</span></button>
        </div>
        <section class="home-question">
          <span>地图与关系都只开一扇窗</span>
          <p>此时需要哪些人、哪些地点，才显示多少。全量人物、关系与历史地图留在研究视图，不进入首次阅读。</p>
        </section>
      </section>
    `;
  }

  function renderRoute(options = {}) {
    closeOverlayNow();
    renderTopbar();
    renderTabs();
    const isReader = state.route.name === "reader";
    els.content.className = `content${isReader ? " reader-content" : ""}`;
    els.tabbar.hidden = isReader;
    els.dock.hidden = !isReader;

    if (state.route.name === "home") els.content.innerHTML = renderHome();
    else if (state.route.name === "episode") els.content.innerHTML = renderEpisode();
    else if (state.route.name === "reader") els.content.innerHTML = renderReader();
    else if (state.route.name === "people") els.content.innerHTML = renderPeople();
    else els.content.innerHTML = renderAtlas();

    if (isReader) {
      renderReadingDock();
      els.progress.style.width = `${Math.round(readingProgress.total * 100)}%`;
      const targetScene = options.scene ?? state.route.scene ?? readingProgress.scene;
      requestAnimationFrame(() => {
        if (options.restoreScroll && state.scrollPositions.has(routeKey(state.route))) {
          els.content.scrollTop = state.scrollPositions.get(routeKey(state.route));
        } else {
          scrollToScene(targetScene, false);
        }
        updateReadingPosition();
      });
    } else {
      els.progress.style.width = "0%";
      requestAnimationFrame(() => {
        const key = routeKey(state.route);
        els.content.scrollTop = state.scrollPositions.get(key) || 0;
      });
    }
    els.routeStatus.textContent = `${routeTitle(state.route.name)}已打开`;
  }

  function renderReadingDock() {
    const active = state.activeScene;
    els.dock.innerHTML = `
      <button type="button" data-action="prev-scene" aria-label="上一场" ${active <= 0 ? "disabled" : ""}>${ICONS.left}</button>
      <div class="dock-center"><span>9场连续阅读</span><b id="dockSceneTitle">${escapeHtml(SCENES[active]?.title || "")}</b></div>
      <button type="button" data-action="next-scene" data-scene="${active + 1}" aria-label="下一场" ${active >= SCENES.length - 1 ? "disabled" : ""}>${ICONS.arrow}</button>
    `;
  }

  function updateDock() {
    if (state.route.name !== "reader") return;
    const title = document.getElementById("dockSceneTitle");
    if (title) title.textContent = SCENES[state.activeScene]?.title || "";
    const [prevButton, nextButton] = els.dock.querySelectorAll("button");
    if (prevButton) prevButton.disabled = state.activeScene <= 0;
    if (nextButton) {
      nextButton.disabled = state.activeScene >= SCENES.length - 1;
      nextButton.dataset.scene = String(state.activeScene + 1);
    }
    const percent = document.getElementById("readerPercent");
    if (percent) percent.textContent = `${Math.round(readingProgress.total * 100)}%`;
  }

  function scrollToScene(index, smooth = true) {
    const bounded = Math.max(0, Math.min(SCENES.length - 1, Number(index) || 0));
    const scene = document.getElementById(`scene-${bounded}`);
    if (!scene) return;
    const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    scene.scrollIntoView({ behavior: smooth && !reduced ? "smooth" : "auto", block: "start" });
    state.activeScene = bounded;
    readingProgress.scene = bounded;
    readingProgress.ratio = 0;
    saveProgress();
    updateDock();
  }

  function updateReadingPosition() {
    if (state.route.name !== "reader") return;
    const scenes = [...els.content.querySelectorAll("[data-scene-index]")];
    if (!scenes.length) return;
    const anchor = els.content.getBoundingClientRect().top + 90;
    let active = readingProgress.scene;
    let ratioInScene = 0;
    scenes.forEach((scene, index) => {
      const rect = scene.getBoundingClientRect();
      if (rect.top <= anchor) {
        active = index;
        ratioInScene = Math.max(0, Math.min(1, (anchor - rect.top) / Math.max(rect.height, 1)));
      }
    });
    const total = Math.max(0, Math.min(1, (active + ratioInScene) / SCENES.length));
    state.activeScene = active;
    readingProgress = {
      episode: EPISODE_ID,
      scene: active,
      ratio: ratioInScene,
      total,
      updatedAt: new Date().toISOString()
    };
    els.progress.style.width = `${Math.round(total * 100)}%`;
    updateDock();
    window.clearTimeout(state.saveTimer);
    state.saveTimer = window.setTimeout(saveProgress, 180);
  }

  function navigate(name, options = {}) {
    const next = name === "reader"
      ? { name: "reader", scene: Number(options.scene ?? readingProgress.scene) || 0 }
      : { name };
    state.scrollPositions.set(routeKey(state.route), els.content.scrollTop);
    state.route = next;
    state.sheetStack = [];
    const historyState = { route: next, sheetStack: [] };
    if (options.replace) history.replaceState(historyState, "", routeHash(next));
    else history.pushState(historyState, "", routeHash(next));
    renderRoute({ scene: next.scene, restoreScroll: false });
    els.content.focus({ preventScroll: true });
  }

  function openSheet(sheet) {
    state.sheetStack.push(sheet);
    history.pushState(
      { route: state.route, sheetStack: [...state.sheetStack] },
      "",
      location.href
    );
    renderSheet();
  }

  function closeSheet() {
    if (state.sheetStack.length) history.back();
  }

  function closeOverlayNow() {
    els.overlay.innerHTML = "";
    document.body.style.overflow = "";
  }

  function renderSheet() {
    if (!state.sheetStack.length) {
      closeOverlayNow();
      return;
    }
    const sheet = state.sheetStack[state.sheetStack.length - 1];
    let content = "";
    if (sheet.kind === "person") content = personSheet(sheet.id);
    else if (sheet.kind === "event") content = eventSheet(sheet.id);
    else if (sheet.kind === "map") content = mapSheet();
    else if (sheet.kind === "relations") content = relationsSheet();
    els.overlay.innerHTML = `
      <div class="overlay" data-action="close-sheet" role="presentation">
        <section class="sheet" role="dialog" aria-modal="true" aria-label="${sheet.kind === "person" ? "人物详传" : sheet.kind === "event" ? "史实节点" : sheet.kind === "map" ? "地图说明" : "人物关系"}">
          <div class="sheet-handle" aria-hidden="true"></div>
          ${content}
        </section>
      </div>
    `;
    requestAnimationFrame(() => {
      const close = els.overlay.querySelector(".sheet-close");
      close?.focus({ preventScroll: true });
    });
  }

  function personSheet(id) {
    const person = personById(id);
    if (!person) return "";
    return `
      <header class="sheet-head">
        <div class="sheet-heading">
          <span>人物详传</span>
          <h2>${escapeHtml(person.name)}</h2>
          <p>${escapeHtml([person.role, person.years].filter(Boolean).join(" · "))}</p>
        </div>
        <button class="icon-button sheet-close" type="button" data-action="close-sheet" aria-label="关闭">${ICONS.close}</button>
      </header>
      <div class="sheet-body">
        <div class="dossier-meta">
          <span>${escapeHtml(person.side || "史料人物")}</span>
          <span>${escapeHtml(person.contentTier === "core" ? "核心详传" : "标准档案 · 阶段补写")}</span>
          <span>${escapeHtml(`${person.eventIds?.length || 0}个关联事件`)}</span>
          <span>${escapeHtml(`${person.deeds?.length || 0}条大事`)}</span>
        </div>
        <p class="dossier-lede">${escapeHtml(person.arc || "")}</p>

        <section class="dossier-section">
          <h3>生平详传</h3>
          ${splitParagraphs(person.bio || "完整详传尚在载入。", 190).map((paragraph) => `<p>${escapeHtml(paragraph)}</p>`).join("")}
        </section>

        ${Array.isArray(person.stages) && person.stages.length ? `
          <section class="dossier-section">
            <h3>人生阶段</h3>
            ${person.stages.map((stage) => `
              <article class="life-stage">
                <b>${escapeHtml(stage.title || "")}</b>
                <span>${escapeHtml(stage.year || "")}</span>
                <p>${escapeHtml(stage.text || "")}</p>
              </article>
            `).join("")}
          </section>
        ` : ""}

        ${Array.isArray(person.deeds) && person.deeds.length ? `
          <section class="dossier-section">
            <h3>重要节点</h3>
            <ul class="deed-list">
              ${person.deeds.map(([year, deed]) => `<li><b>${escapeHtml(year)}</b><span>${escapeHtml(deed)}</span></li>`).join("")}
            </ul>
          </section>
        ` : ""}

        ${person.memoir ? `
          <section class="dossier-section memoir">
            <h3>人物自述</h3>
            ${splitParagraphs(person.memoir, 190).map((paragraph) => `<p>${escapeHtml(paragraph)}</p>`).join("")}
          </section>
        ` : ""}

        <div class="source-note">
          ${escapeHtml(sourceLabel())}<br>
          生平与大事来自现有内容库；本轮新增人物阶段为竖切片编辑稿，需补史源。${person.id === "yuqian" ? "于谦刑场有西市、崇文门外两说。" : ""}
        </div>
      </div>
    `;
  }

  function eventSheet(id) {
    const event = eventById(id);
    const people = (event.people || []).slice(0, 8);
    return `
      <header class="sheet-head">
        <div class="sheet-heading">
          <span>史实节点</span>
          <h2>${escapeHtml(event.title || id)}</h2>
          <p class="event-detail-date">${escapeHtml([event.era, event.date, event.place].filter(Boolean).join(" · "))}</p>
        </div>
        <button class="icon-button sheet-close" type="button" data-action="close-sheet" aria-label="关闭">${ICONS.close}</button>
      </header>
      <div class="sheet-body event-detail">
        ${splitParagraphs(event.text || "史实正文尚在载入。").map((paragraph) => `<p>${escapeHtml(paragraph)}</p>`).join("")}
        ${event.cost ? `<div class="cost">代价：${escapeHtml(event.cost)}</div>` : ""}
        ${event.hook ? `<div class="cost">这一节点留下的问题：${escapeHtml(event.hook)}</div>` : ""}
        ${people.length ? `
          <section class="dossier-section">
            <h3>相关人物</h3>
            <div class="scene-cast">
              ${people.map((personId) => {
                const person = personById(personId);
                return `<button class="person-pill" type="button" data-action="open-person" data-person="${personId}">${escapeHtml(person?.name || personId)}</button>`;
              }).join("")}
            </div>
          </section>
        ` : ""}
        <div class="source-note">${escapeHtml(sourceLabel())}</div>
      </div>
    `;
  }

  function mapSheet() {
    return `
      <header class="sheet-head">
        <div class="sheet-heading">
          <span>为什么是这里</span>
          <h2>北京九门与瓦剌来路</h2>
          <p>只显示这一幕需要的三个空间：来路、城门、皇城。</p>
        </div>
        <button class="icon-button sheet-close" type="button" data-action="close-sheet" aria-label="关闭">${ICONS.close}</button>
      </header>
      <div class="sheet-body map-sheet">
        ${cityMapSvg().replace('class="film-card-map"', 'class="gate-map"')}
        <div class="event-facts">
          <span class="event-fact">北 · 大同、宣府来警</span>
          <span class="event-fact">西 · 西直门承压</span>
          <span class="event-fact">北门 · 德胜门诱敌</span>
        </div>
        <div class="source-note">城址与门名依据史料地名；线条、比例和路线为阅读示意，不作为历史地理坐标使用。</div>
      </div>
    `;
  }

  function relationsSheet() {
    const nodes = [
      { id: "zhu_qizhen", x: 50, y: 13, relation: "皇权 · 生死" },
      { id: "zhu_qiyu", x: 84, y: 33, relation: "主君 · 兵部" },
      { id: "shi_heng", x: 84, y: 71, relation: "同袍 → 政敌" },
      { id: "xu_youzhen", x: 50, y: 91, relation: "南迁 · 夺门" },
      { id: "sun_taihou", x: 16, y: 71, relation: "定策 · 清算" },
      { id: "yexian", x: 16, y: 33, relation: "守城对手" }
    ];
    return `
      <header class="sheet-head">
        <div class="sheet-heading">
          <span>谁在推他</span>
          <h2>于谦的六条直接关系</h2>
          <p>只保留此刻会改变选择的人，不打开全量 815 条关系。</p>
        </div>
        <button class="icon-button sheet-close" type="button" data-action="close-sheet" aria-label="关闭">${ICONS.close}</button>
      </header>
      <div class="sheet-body">
        <div class="node-map">
          <svg viewBox="0 0 360 280" aria-hidden="true">
            <circle cx="180" cy="140" r="87" fill="none" stroke="#2f2923"/>
            ${nodes.map((node) => {
              const x = node.x * 3.6;
              const y = node.y * 2.8;
              const strong = ["shi_heng", "xu_youzhen"].includes(node.id);
              return `<path d="M180 140L${x} ${y}" stroke="${strong ? "#70baa8" : "#4a4035"}" stroke-width="${strong ? 2 : 1.2}" ${strong ? 'stroke-dasharray="4 5"' : ""}/>`;
            }).join("")}
          </svg>
          <button class="relation-node center" type="button" data-action="open-person" data-person="yuqian" style="left:50%;top:50%"><b>于谦</b><span>兵部尚书</span></button>
          ${nodes.map((node) => {
            const person = personById(node.id);
            return `
              <button class="relation-node" type="button" data-action="open-person" data-person="${node.id}" style="left:${node.x}%;top:${node.y}%">
                <b>${escapeHtml(person?.name || node.id)}</b><span>${escapeHtml(node.relation)}</span>
              </button>
            `;
          }).join("")}
        </div>
        <p class="relation-legend">虚线表示关系在此集中发生对抗性转折。关系由共同事件共现与人工规则生成，当前标注为“推断关系”；它不是史料中已经确认的亲族谱或职官表。</p>
      </div>
    `;
  }

  function showToast(message) {
    els.toast.textContent = message;
    els.toast.classList.add("show");
    window.clearTimeout(showToast.timer);
    showToast.timer = window.setTimeout(() => els.toast.classList.remove("show"), 2200);
  }

  function handleAction(action, target) {
    if (action === "resume") navigate("reader", { scene: readingProgress.scene });
    else if (action === "start-episode") navigate("reader", { scene: 0 });
    else if (action === "open-scene") navigate("reader", { scene: Number(target.dataset.scene) || 0 });
    else if (action === "next-scene") {
      const next = Number(target.dataset.scene);
      if (Number.isFinite(next) && next < SCENES.length) scrollToScene(next);
    } else if (action === "prev-scene") scrollToScene(Math.max(0, state.activeScene - 1));
    else if (action === "finish-episode") navigate("episode");
    else if (action === "next-episode-teaser") showToast("下一集《西厂与流民》将在 E09 竖切片确认后接入");
    else if (action === "back-from-reader") {
      navigate("episode");
    } else if (action === "back-home") navigate("home");
    else if (action === "open-person") openSheet({ kind: "person", id: target.dataset.person });
    else if (action === "open-event") openSheet({ kind: "event", id: target.dataset.event });
    else if (action === "open-map") openSheet({ kind: "map" });
    else if (action === "open-relations") openSheet({ kind: "relations" });
    else if (action === "close-sheet") closeSheet();
    else if (action === "toast") showToast(target.dataset.message || "演示功能");
  }

  els.app.addEventListener("click", (event) => {
    const routeButton = event.target.closest("[data-route]");
    if (routeButton) {
      navigate(routeButton.dataset.route);
      return;
    }
    const actionButton = event.target.closest("[data-action]");
    if (!actionButton) return;
    if (actionButton.classList.contains("overlay")) return;
    handleAction(actionButton.dataset.action, actionButton);
  });

  els.overlay.addEventListener("click", (event) => {
    if (event.target.classList.contains("overlay")) closeSheet();
  });

  document.addEventListener("keydown", (event) => {
    if (event.key === "Escape" && state.sheetStack.length) {
      event.preventDefault();
      closeSheet();
    }
  });

  els.content.addEventListener("scroll", () => {
    if (state.scrollFrame) return;
    state.scrollFrame = requestAnimationFrame(() => {
      state.scrollFrame = 0;
      state.scrollPositions.set(routeKey(state.route), els.content.scrollTop);
      if (state.route.name === "reader") updateReadingPosition();
    });
  }, { passive: true });

  window.addEventListener("popstate", (event) => {
    const nextState = event.state;
    if (nextState?.route) {
      const sameRoute = routeKey(nextState.route) === routeKey(state.route);
      state.route = nextState.route;
      state.sheetStack = Array.isArray(nextState.sheetStack) ? nextState.sheetStack : [];
      if (sameRoute) {
        if (state.sheetStack.length) renderSheet();
        else closeOverlayNow();
      } else {
        renderRoute({ restoreScroll: true });
      }
      return;
    }
    state.route = parseRoute(location.hash);
    state.sheetStack = [];
    renderRoute({ restoreScroll: true });
  });

  async function loadAtlas() {
    try {
      const response = await fetch(new URL("../大明王朝iOS/content-bundle.json", location.href), { cache: "no-store" });
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      state.atlas = await response.json();
    } catch (error) {
      console.warn("Content bundle could not be loaded; using the local demo fallback.", error);
    } finally {
      state.loading = false;
    }
  }

  function setClock() {
    const now = new Date();
    els.statusTime.textContent = `${now.getHours()}:${String(now.getMinutes()).padStart(2, "0")}`;
  }

  async function init() {
    setClock();
    const initial = parseRoute(location.hash);
    state.route = initial;
    history.replaceState({ route: initial, sheetStack: [] }, "", routeHash(initial));
    renderRoute();
    await loadAtlas();
    renderRoute({ scene: state.route.scene, restoreScroll: true });
  }

  init();
})();
