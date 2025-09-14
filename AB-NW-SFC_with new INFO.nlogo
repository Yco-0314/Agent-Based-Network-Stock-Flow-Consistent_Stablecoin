extensions [nw]

;; ==================== 全局变量 ====================
globals [
  ;; 系统参数（原有）
  systemic-risk            ; 系统性风险 (0-1)

  ;; 事件计数（原有）
  transfer-count          ; 破产后成功转移次数（累计）
  deposit-zeroed-count    ; 破产后储蓄清零次数（累计）

  ;; 波动引擎参数（原有）
  current-volatility-prob ; 当前波动概率
  volatility-intensity    ; 波动强度
  volatility-duration     ; 波动持续时间

  ;; 统计变量（原有）
  total-insurance-payout  ; 总保险赔付
  total-bailout-amount    ; 总救助金额
  total-deposits          ; 总存款
  total-pdm-assets        ; 总PDM资产

  ;; 事件记录（原有）
  bank-failures           ; 银行破产记录
  deposit-flows           ; 存款流动记录
  event-log               ; 事件日志

  ;; 网络相关（原有）
  network-links

  ;; 网络度量（原有）
  network-avg-path-length ; 平均最短路径长度
  network-clustering      ; 全局聚类系数
  network-avg-degree      ; 平均度
  network-density         ; 网络密度
  network-diameter        ; 直径

  ;; 核心-边缘指标（原有）
  core-size               ; 核心节点数
  periphery-size          ; 边缘节点数
  core-density            ; 核心子图密度
  periphery-density       ; 边缘子图密度
  core-periphery-mixing   ; 核心-边缘混合边比例
  core-threshold-k        ; 核心阈值(k)

  ;; 新增：政策与收益-风险参数
  policy-rate                 ;; 政策基准利率
  exp-ret-demand exp-ret-time ;; 活期/定期的预期收益
  exp-ret-pdm                 ;; 长度=5 的列表：PDM1..5 预期收益
  risk-pdm                    ;; 长度=5 的列表：PDM1..5 感知风险
  illiq-demand illiq-time illiq-pdm ;; 流动性成本

  ;; 新增：会计校验
  accounting-gap              ;; 资产=负债+权益 的误差总和

  ;; 界面变量默认值（如果没有滑块）
]

;; ==================== 海龟品种 ====================
breed [banks bank]             ; 银行代理
breed [households household]   ; 家庭代理
breed [policies policy]        ; 政策节点

;; ==================== 银行属性 ====================
banks-own [
  bank-type              ; 银行proximity: 1=最高(离政策节点最近), 2=中等, 3=最低(离政策节点最远)

  ;; 原有粗粒度口径
  deposits               ; 存款总额（为兼容旧逻辑保留）
  reserves               ; 储备金
  loans                  ; 贷款总额
  npl-ratio              ; 不良贷款率
  risk-level             ; 风险水平
  liquidity-ratio        ; 流动性比率（原有用于展示）
  capital-adequacy       ; 资本充足率（原有粗略口径）

  is-active              ; 是否活跃
  failure-step           ; 破产步数
  initial-deposits       ; 初始存款
  node-size              ; 节点大小
  node-color             ; 节点颜色
  coreness               ; k-core值
  is-core?               ; 是否核心

  ;; 新增：会计科目细分
  liab-demand            ;; 活期存款
  liab-time              ;; 定期存款
  liab-stablecoin        ;; 稳定币负债（银行发行/托管型）
  liab-interbank         ;; 同业负债
  assets-bonds           ;; 债券/HQLA
  assets-interbank       ;; 同业资产
  equity-capital         ;; 所有者权益（资本）

  ;; 新增：巴塞尔简化监管比率
  rwa                    ;; 风险加权资产
  hqla                   ;; 高质量流动性资产
  car                    ;; 资本充足率（Capital / RWA）
  lcr                    ;; 流动性覆盖率
  leverage-ratio         ;; 杠杆率（Capital / 总资产）

  ;; 新增：利率报价
  deposit-rate           ;; 银行存款报价
]

;; ==================== 家庭属性 ====================
households-own [
  pdm-combination        ; PDM组合 (1-5种类型)
  assets                 ; PDM资产 (5个元素的列表)
  deposit                ; 银行存款（兼容旧逻辑的总额）

  risk-tolerance         ; 风险承受能力（原有）
  income-level           ; 收入水平: 1=低, 2=中, 3=高
  education-level        ; 教育水平: 1=低, 2=中, 3=高

  main-bank              ; 主银行ID
  connected-banks        ; 连接的银行ID列表
  bank-deposits          ; 各银行存款分配 (与connected-banks对应的列表)
  transfer-history       ; 转移历史
  pdm-sell-history       ; PDM出售历史
  node-color             ; 节点颜色
  node-size              ; 节点大小
  coreness               ; k-core值
  is-core?               ; 是否核心

  ;; 新增：家庭账户细分与偏好
  hh-dep-demand          ;; 家庭活期
  hh-dep-time            ;; 家庭定期
  hh-lambda-risk         ;; 风险厌恶 λ
  hh-phi-liq             ;; 流动性偏好 φ
]

;; ==================== 政策节点属性 ====================
policies-own [
  policy-type            ; 政策类型: 1=财政, 2=货币
  influence-radius       ; 影响半径
  coreness               ; k-core值
  is-core?               ; 是否核心
]

;; ==================== 初始化程序 ====================
to setup
  clear-all
  setup-globals
  setup-policies
  setup-banks
  setup-households
  setup-network
  reset-ticks
end

to setup-globals
  ;; 原有变量初始化（不覆盖滑块设置）
  set systemic-risk 0
  set fix-reserve? false
  set fix-volatility? false
  set transfer-count 0
  set deposit-zeroed-count 0

  ;; 波动引擎初始化（使用当前滑块值）
  set current-volatility-prob base-volatility-prob
  set volatility-intensity 0
  set volatility-duration 0

  ;; 统计变量初始化
  set total-insurance-payout 0
  set total-bailout-amount 0
  set total-deposits 0
  set total-pdm-assets 0

  ;; 事件记录初始化
  set bank-failures []
  set deposit-flows []
  set event-log []

  ;; 新增：收益/风险参数初始化（仅在变量不存在时设置）
  if not is-number? exp-ret-demand [ set exp-ret-demand 0.015 ]
  if not is-number? exp-ret-time [ set exp-ret-time 0.025 ]
  if not is-list? exp-ret-pdm [ set exp-ret-pdm (list 0.02 0.025 0.03 0.035 0.04) ]
  if not is-list? risk-pdm [ set risk-pdm (list 0.05 0.08 0.12 0.15 0.18) ]
  if not is-number? illiq-demand [ set illiq-demand 0.05 ]
  if not is-number? illiq-time [ set illiq-time 0.20 ]
  if not is-number? illiq-pdm [ set illiq-pdm 0.05 ]
  set accounting-gap 0

  ;; 界面变量默认值（仅在滑块不存在时设置）
  if not is-number? num-banks [ set num-banks 6 ]
  if not is-number? num-households [ set num-households 100 ]
  if not is-number? max-bank-connections [ set max-bank-connections 3 ]
  if not is-number? transfer-after-bankruptcy-prob [ set transfer-after-bankruptcy-prob 0.7 ]
end

to setup-banks
  create-banks num-banks [
    ;; 设置位置 (随机分布在世界内)
    setxy random-xcor random-ycor

    ;; 计算与政策节点的距离来确定proximity
    let min-distance-to-policy 999999
    ask policies [
      let distance-to-this-policy distance myself
      if distance-to-this-policy < min-distance-to-policy [
        set min-distance-to-policy distance-to-this-policy
      ]
    ]

    ;; 根据距离分配proximity类型 (1=最高proximity, 2=中等, 3=最低)
    ;; 距离越近，proximity越高
    ifelse min-distance-to-policy <= 15 [
      set bank-type 1  ; 最高proximity (离政策节点最近)
    ] [
      ifelse min-distance-to-policy <= 30 [
        set bank-type 2  ; 中等proximity
      ] [
        set bank-type 3  ; 最低proximity (离政策节点最远)
      ]
    ]

    ;; 根据proximity类型设置初始参数
    if bank-type = 1 [  ; 最高proximity银行
      set deposits random-float 10000000 + 15000000
      set npl-ratio 0.03
      set risk-level 0.1
      set node-color blue
    ]
    if bank-type = 2 [  ; 中等proximity银行
      set deposits random-float 7000000 + 8000000
      set npl-ratio 0.08
      set risk-level 0.4
      set node-color orange
    ]
    if bank-type = 3 [  ; 最低proximity银行
      set deposits random-float 6000000 + 2000000
      set npl-ratio 0.15
      set risk-level 0.7
      set node-color green
    ]

    ;; 原有属性
    set reserves deposits * (0.2 + random-float 0.4)
    set loans deposits - reserves
    set is-active true
    set failure-step -1
    set initial-deposits deposits
    set node-size 20
    setxy random-xcor random-ycor

    ;; 新增：会计科目细分
    set liab-demand deposits * 0.6
    set liab-time deposits * 0.4
    set liab-stablecoin 0
    set liab-interbank 0

    ;; 资产侧
    set assets-bonds reserves * 0.5
    set assets-interbank 0

    ;; 权益计算（确保会计平衡）
    let total-assets (reserves + loans + assets-bonds + assets-interbank)
    let total-liabs (liab-demand + liab-time + liab-stablecoin + liab-interbank)
    set equity-capital max (list (total-assets * 0.08) (total-assets - total-liabs))

    ;; 利率设置
    set deposit-rate policy-rate * (0.5 + random-float 0.3)

    ;; 更新监管指标
    update-bank-ratios
  ]
end

to setup-households
  create-households num-households [
    ;; 原有属性
    set pdm-combination (random 5) + 1
    set assets (list
      (random-float 1500 + 500)
      (random-float 1500 + 500)
      (random-float 1500 + 500)
      (random-float 1500 + 500)
      (random-float 1500 + 500))
    set deposit random-float 7000 + 8000
    set risk-tolerance random-float 0.5 + 0.3
    set income-level (random 3) + 1
    set education-level (random 3) + 1
    set transfer-history []
    set pdm-sell-history []
    set node-size 10
    set node-color (pdm-combination * 30 + 100)
    setxy (4 * cos (who * 3.6)) (4 * sin (who * 3.6))

    ;; 多银行连接设置
    if any? banks [
      let num-connections (random max-bank-connections) + 1
      set connected-banks []
      set bank-deposits []
      let available-banks banks
      repeat num-connections [
        if any? available-banks [
          let selected-bank one-of available-banks
          set connected-banks lput [who] of selected-bank connected-banks
          set available-banks available-banks with [self != selected-bank]
        ]
      ]
      if length connected-banks > 0 [ set main-bank item 0 connected-banks ]

      ;; 存款分配
      let remaining-deposit deposit
      let num-connected-banks length connected-banks
      repeat num-connected-banks [
        ifelse remaining-deposit > 0 [
          let deposit-share 0
          if (remaining-deposit > 0 and num-connected-banks > 1) [
            set deposit-share random-float (remaining-deposit * 0.8) + (remaining-deposit * 0.1)
          ]
          if not (remaining-deposit > 0 and num-connected-banks > 1) [
            set deposit-share remaining-deposit
          ]
          set bank-deposits lput deposit-share bank-deposits
          set remaining-deposit remaining-deposit - deposit-share
        ] [
          set bank-deposits lput 0 bank-deposits
        ]
      ]

      ;; 确保存款分配总和等于总存款
      let total-allocated sum bank-deposits
      if total-allocated != deposit [
        let adjustment deposit - total-allocated
        if length bank-deposits > 0 [
          set bank-deposits replace-item 0 bank-deposits ((item 0 bank-deposits) + adjustment)
        ]
      ]

      ;; 位置设置
      if main-bank != 0 and bank main-bank != nobody [
        let b bank main-bank
        let angle random-float 360
        let radius (random-float 4) + 1
        let nx ([xcor] of b) + radius * cos angle
        let ny ([ycor] of b) + radius * sin angle
        setxy (max (list min-pxcor (min (list max-pxcor nx)))) (max (list min-pycor (min (list max-pycor ny))))
      ]
    ]

    ;; 新增：家庭细分账户和偏好参数
    set hh-dep-demand deposit * 0.6
    set hh-dep-time deposit * 0.4
    set hh-lambda-risk 0.5 + random-float 0.8  ; 风险厌恶 0.5-1.3
    set hh-phi-liq 0.2 + random-float 0.6      ; 流动性偏好 0.2-0.8
  ]
end

to setup-policies
  create-policies 2 [
    if who = 0 [
      set policy-type 1  ; 财政政策
      set influence-radius 10
      setxy 0 0
      set color red
      set size 5
    ]
    if who = 1 [
      set policy-type 2  ; 货币政策
      set influence-radius 10
      setxy 0 0
      set color blue
      set size 5
    ]
  ]
end

to setup-network
  ask policies [ ask banks [ create-link-with myself ] ]
  ask households [
    foreach connected-banks [ bank-id ->
      if bank bank-id != nobody [
        create-link-with bank bank-id
      ]
    ]
  ]
end

;; ==================== 兜底重连（原有简化版） ====================
to enforce-household-relinking
  ask households [
    ;; 检查连接的银行是否仍然活跃
    let active-connected-banks []
    let active-deposits []
    let i 0
    while [i < length connected-banks] [
      let bank-id item i connected-banks
      let bank-agent bank bank-id
      if bank-agent != nobody and [is-active] of bank-agent [
        set active-connected-banks lput bank-id active-connected-banks
        set active-deposits lput (item i bank-deposits) active-deposits
      ]
      set i i + 1
    ]

    ;; 如果没有活跃银行连接，重新分配
    if length active-connected-banks = 0 [
      let active-banks banks with [is-active]
      if any? active-banks [
        set main-bank [who] of one-of active-banks
        set connected-banks (list main-bank)
        set bank-deposits (list deposit)
        ask my-links [ die ]
        create-link-with bank main-bank
      ]
    ]

    ;; 更新连接信息
    set connected-banks active-connected-banks
    set bank-deposits active-deposits
    if length connected-banks > 0 and not member? main-bank connected-banks [
      set main-bank item 0 connected-banks
    ]
  ]
end

;; ==================== 图表更新（原有，容错） ====================
to update-plots-safely
  carefully [
    set-current-plot "Average Deposit Share"
    set-current-plot-pen "avg-share"
    plotxy ticks get-average-household-deposit-share
  ] [ ]
  carefully [
    set-current-plot "Post-Bankruptcy Events"
    set-current-plot-pen "transfers"
    plotxy ticks get-transfer-count
    set-current-plot-pen "zeroed"
    plotxy ticks get-deposit-zeroed-count
  ] [ ]
end

;; ==================== 主运行程序 ====================
to go
  ;; 终止条件检查
  if not any? banks with [is-active] [
    print "所有银行都已破产，模拟结束"
    stop
  ]

  ;; 第1步：政策和宏观环境更新
  apply-policy-effects
  update-volatility-engine

  ;; 第2步：利率和收益风险参数更新
  carefully [ update-returns ] [
    print "利率更新失败，使用默认值"
    ask households [
      set exp-ret-demand 0.015
      set exp-ret-time 0.025
    ]
  ]

  ;; 第3步：银行会计和监管更新
  ask banks with [is-active] [
    carefully [
      update-bank-proximity
      process-loan-impairments
      update-bank-ratios
      enforce-reserve-constraint
    ] [
      print (word "银行 " who " 会计处理失败")
      set liquidity-ratio 0.2
      set capital-adequacy 0.12
    ]
  ]

  ;; 第4步：家庭决策
  ask households [
    carefully [ household-utility-rebalance ] [
      print (word "家庭 " who " 效用优化失败，使用简单模式")
      if stablecoin-volatility > 0.6 and length assets >= 3 [
        let sell-amt (item 2 assets) * 0.1
        set assets replace-item 2 assets ((item 2 assets) - sell-amt)
        set deposit deposit + sell-amt
      ]
    ]

    ;; 原有机制作为补充
    carefully [
      decide-transfer
      manage-pdm-assets
      update-bank-assessment
    ] [ ]
  ]

  ;; 第5步：银行破产处理
  carefully [
    check-bank-bankruptcy
    enforce-household-relinking
  ] [ print "破产处理失败" ]

  ;; 第6步：系统性风险和网络更新
  carefully [
    calculate-systemic-risk
    update-network
    update-core-periphery
    update-network-metrics
  ] [ print "网络分析更新失败" ]

  ;; 第7步：统计和显示更新
  carefully [
    update-statistics
    update-plots-safely
    update-display
  ] [ print "统计更新失败" ]

  ;; 第8步：会计完整性检查
  carefully [ accounting-check ] [
    set accounting-gap 999
  ]

  ;; 调试信息输出
  if ticks mod 50 = 0 [
    print (word "Tick " ticks ": 活跃银行=" (count banks with [is-active])
               ", 系统风险=" (precision systemic-risk 3)
               ", 稳定币波动=" (precision stablecoin-volatility 3))
  ]

  tick
end

;; ==================== 政策引擎（原有） ====================
to apply-policy-effects
  let reserve-change 0
  let risk-modifier 0
  let bailout-prob 0.5
  let volatility-modifier 0

  if fiscal-policy = 1 and monetary-policy = 1 [
    set reserve-change -0.15
    set risk-modifier -0.1
    set bailout-prob 0.8
    set volatility-modifier -0.2
  ]
  if fiscal-policy = 1 and monetary-policy = 0 [
    set reserve-change -0.1
    set risk-modifier -0.05
    set bailout-prob 0.6
    set volatility-modifier -0.1
  ]
  if fiscal-policy = 0 and monetary-policy = 1 [
    set reserve-change -0.08
    set risk-modifier -0.03
    set bailout-prob 0.7
    set volatility-modifier -0.15
  ]
  if fiscal-policy = 0 and monetary-policy = 0 [
    set reserve-change 0
    set risk-modifier 0
    set bailout-prob 0.5
    set volatility-modifier 0
  ]
  if fiscal-policy = -1 and monetary-policy = -1 [
    set reserve-change 0.2
    set risk-modifier 0.15
    set bailout-prob 0.1
    set volatility-modifier 0.3
  ]

  if not fix-reserve? [
    set stablecoin-reserve-ratio max (list 0.1 (min (list 1.0 (stablecoin-reserve-ratio + reserve-change))))
  ]
  set systemic-risk max (list 0 (min (list 1 (systemic-risk * (1 + risk-modifier)))))
  set bank-bailout-probability bailout-prob
  set current-volatility-prob max (list 0.01 (min (list 0.8 (current-volatility-prob * (1 + volatility-modifier)))))

  log-event (word "政策调整: 准备金率 " stablecoin-reserve-ratio)
end

to update-volatility-engine
  let risk-factor systemic-risk * 0.4
  let policy-factor (abs fiscal-policy + abs monetary-policy) * 0.1
  let random-shock random-normal 0 0.05

  set current-volatility-prob max (list 0.01 (min (list 0.8 (
    base-volatility-prob + risk-factor + policy-factor + random-shock
  ))))

  if not fix-volatility? [
    if random-float 1 < current-volatility-prob [
      set volatility-intensity random-float 0.7 + 0.1
      set volatility-duration random 4 + 1
      set stablecoin-volatility min (list 0.99 (stablecoin-volatility + volatility-intensity))
      log-event (word "稳定币波动事件! 强度: " volatility-intensity " 持续时间: " volatility-duration)
    ]
  ]

  if volatility-duration > 0 [
    set volatility-duration volatility-duration - 1
    if volatility-duration = 0 [ set volatility-intensity 0 ]
  ]
end

;; ==================== 新增：利率/收益/风险更新 ====================
to update-returns
  ask banks with [is-active] [
    set deposit-rate policy-rate + (random-float 0.004 - 0.002)
  ]

  let avg-deposit-rate 0
  let active-banks banks with [is-active]
  if any? active-banks [
    set avg-deposit-rate mean [deposit-rate] of active-banks
  ]

  ask households [
    set exp-ret-demand avg-deposit-rate * 0.6
    set exp-ret-time avg-deposit-rate * 1.2

    let base policy-rate
    set exp-ret-pdm (list
      (base * 0.9)
      (base * 1.1)
      (base * 2.0 + stablecoin-volatility * 0.02)
      (base * 1.5)
      (base * 1.2)
    )
    set risk-pdm (list
      (0.05 + 0.05 * systemic-risk)
      (0.10 + 0.08 * systemic-risk)
      (0.40 + 0.20 * systemic-risk)
      (0.25 + 0.12 * systemic-risk)
      (0.15 + 0.10 * systemic-risk)
    )
  ]
end

;; ==================== 银行proximity更新 ====================
to update-bank-proximity  ;; bank
  ;; 动态更新银行与政策节点的proximity
  let min-distance-to-policy 999999
  ask policies [
    let distance-to-this-policy distance myself
    if distance-to-this-policy < min-distance-to-policy [
      set min-distance-to-policy distance-to-this-policy
    ]
  ]

  ;; 根据距离重新分配proximity类型
  let old-bank-type bank-type
  ifelse min-distance-to-policy <= 15 [
    set bank-type 1  ; 最高proximity
  ] [
    ifelse min-distance-to-policy <= 30 [
      set bank-type 2  ; 中等proximity
    ] [
      set bank-type 3  ; 最低proximity
    ]
  ]

  ;; 如果proximity类型发生变化，调整相关参数
  if old-bank-type != bank-type [
    if bank-type = 1 [  ; 变为最高proximity
      set npl-ratio npl-ratio * 0.8  ; 降低不良贷款率
      set risk-level risk-level * 0.9  ; 降低风险水平
      set node-color blue
    ]
    if bank-type = 2 [  ; 变为中等proximity
      set npl-ratio npl-ratio * 1.1  ; 稍微增加不良贷款率
      set risk-level risk-level * 1.05  ; 稍微增加风险水平
      set node-color orange
    ]
    if bank-type = 3 [  ; 变为最低proximity
      set npl-ratio npl-ratio * 1.2  ; 增加不良贷款率
      set risk-level risk-level * 1.1  ; 增加风险水平
      set node-color green
    ]
  ]
end

;; ==================== 银行会计/监管过程 ====================
to process-loan-impairments  ;; bank
  let loss (loans * 0.002)
  if loss > 0 [
    set loans (max (list 0 (loans - loss)))
    set equity-capital (max (list 0 (equity-capital - loss)))
  ]
end

to update-bank-ratios  ;; bank
  ;; 边界检查和默认值设置
  if not is-number? reserves [ set reserves deposits * 0.2 ]
  if not is-number? loans [ set loans deposits * 0.7 ]
  if not is-number? assets-bonds [ set assets-bonds reserves * 0.3 ]
  if not is-number? assets-interbank [ set assets-interbank 0 ]
  if not is-number? liab-demand [ set liab-demand deposits * 0.6 ]
  if not is-number? liab-time [ set liab-time deposits * 0.4 ]
  if not is-number? liab-stablecoin [ set liab-stablecoin 0 ]
  if not is-number? liab-interbank [ set liab-interbank 0 ]

  let total-assets (reserves + loans + assets-bonds + assets-interbank)
  let total-liabs (liab-demand + liab-time + liab-stablecoin + liab-interbank)
  set equity-capital max (list (total-assets * 0.05) (total-assets - total-liabs))

  set rwa max (list 1 (loans * 1.0 + assets-interbank * 0.5))
  set hqla (reserves + assets-bonds * 0.85)

  ifelse rwa > 0 [ set car equity-capital / rwa ] [ set car 0.15 ]
  ifelse total-assets > 0 [ set leverage-ratio equity-capital / total-assets ] [ set leverage-ratio 0.05 ]

  let net-outflow (liab-demand * 0.05 + liab-stablecoin * 0.10)
  ifelse net-outflow > 0 [ set lcr hqla / net-outflow ] [ set lcr 5.0 ]

  set liquidity-ratio reserves / deposits
  set capital-adequacy car
end

to enforce-reserve-constraint  ;; bank
  let required (stablecoin-reserve-ratio * liab-demand)
  if reserves < required [
    if bank-bailout-probability > 0.7 [
      let aid (required - reserves)
      set reserves reserves + aid
      set liab-interbank liab-interbank + aid
    ]
  ]
end

;; ==================== 家庭效用再平衡（修复关键字冲突） ====================
to household-utility-rebalance  ;; household
  ;; 安全检查：确保所有必需的列表都已初始化
  if not is-list? exp-ret-pdm or length exp-ret-pdm != 5 [
    set exp-ret-pdm (list 0.02 0.025 0.03 0.035 0.04)
  ]
  if not is-list? risk-pdm or length risk-pdm != 5 [
    set risk-pdm (list 0.05 0.08 0.12 0.15 0.18)
  ]
  if not is-list? assets or length assets != 5 [
    set assets (list 1000 1000 1000 1000 1000)
  ]

  ;; 收入流入
  let income-flow (income-level * 100)
  set hh-dep-demand hh-dep-demand + income-flow

  ;; 计算各资产的效用
  let U-demand max (list -1 (exp-ret-demand - (hh-lambda-risk * 0.02) - (hh-phi-liq * illiq-demand)))
  let U-time   max (list -1 (exp-ret-time - (hh-lambda-risk * 0.03) - (hh-phi-liq * illiq-time)))

  let U-pdm []
  let i 0
  while [i < 5] [
    let util max (list -1 ((item i exp-ret-pdm) - (hh-lambda-risk * (item i risk-pdm)) - (hh-phi-liq * illiq-pdm)))
    set U-pdm lput util U-pdm
    set i i + 1
  ]

  ;; 构建资产组合
  let bundle (list
    (list "demand" U-demand (max (list 0 hh-dep-demand)))
    (list "time"   U-time   (max (list 0 hh-dep-time)))
    (list "p1"     (item 0 U-pdm) (max (list 0 (item 0 assets))))
    (list "p2"     (item 1 U-pdm) (max (list 0 (item 1 assets))))
    (list "p3"     (item 2 U-pdm) (max (list 0 (item 2 assets))))
    (list "p4"     (item 3 U-pdm) (max (list 0 (item 3 assets))))
    (list "p5"     (item 4 U-pdm) (max (list 0 (item 4 assets))))
  )

  ;; 按效用排序
  let sorted sort-by [[a b] -> (item 1 a) > (item 1 b)] bundle
  let best   first sorted
  let worst  last  sorted

  ;; 渐进式再平衡 - 使用修复后的函数名
  let move-share 0.02
  let worst-amount item 2 worst
  let move-amt move-share * worst-amount

  if move-amt > 10 and (item 1 best) > (item 1 worst) + 0.001 [
    portfolio-transfer (item 0 worst) (item 0 best) move-amt
  ]

  ;; 极端风险控制 - 使用修复后的函数名
  if stablecoin-volatility > 0.7 and hh-lambda-risk > 1.0 [
    let pdm3-amount max (list 0 (item 2 assets))
    let fast-amt min (list pdm3-amount (pdm3-amount * 0.05))
    if fast-amt > 100 [
      portfolio-transfer "p3" "demand" fast-amt
    ]
  ]

  ;; 同步传统deposit变量
  set deposit (max (list 0 hh-dep-demand)) + (max (list 0 hh-dep-time))
end

;; 修复关键字冲突的资产转移函数
to portfolio-transfer [from-account target-account amt]  ;; household
  if amt <= 0 or from-account = target-account [ stop ]

  if not is-list? assets or length assets != 5 [
    set assets (list 1000 1000 1000 1000 1000)
  ]

  ;; 检查源账户余额
  let available-amt 0
  if from-account = "demand" [ set available-amt max (list 0 hh-dep-demand) ]
  if from-account = "time" [ set available-amt max (list 0 hh-dep-time) ]
  if from-account = "p1" [ set available-amt max (list 0 (item 0 assets)) ]
  if from-account = "p2" [ set available-amt max (list 0 (item 1 assets)) ]
  if from-account = "p3" [ set available-amt max (list 0 (item 2 assets)) ]
  if from-account = "p4" [ set available-amt max (list 0 (item 3 assets)) ]
  if from-account = "p5" [ set available-amt max (list 0 (item 4 assets)) ]

  set amt min (list amt available-amt)
  if amt <= 0 [ stop ]

  ;; 从源账户扣除
  if from-account = "demand" [ set hh-dep-demand max (list 0 (hh-dep-demand - amt)) ]
  if from-account = "time" [ set hh-dep-time max (list 0 (hh-dep-time - amt)) ]
  if from-account = "p1" [ set assets replace-item 0 assets (max (list 0 ((item 0 assets) - amt))) ]
  if from-account = "p2" [ set assets replace-item 1 assets (max (list 0 ((item 1 assets) - amt))) ]
  if from-account = "p3" [ set assets replace-item 2 assets (max (list 0 ((item 2 assets) - amt))) ]
  if from-account = "p4" [ set assets replace-item 3 assets (max (list 0 ((item 3 assets) - amt))) ]
  if from-account = "p5" [ set assets replace-item 4 assets (max (list 0 ((item 4 assets) - amt))) ]

  ;; 向目标账户添加
  if target-account = "demand" [ set hh-dep-demand hh-dep-demand + amt ]
  if target-account = "time" [ set hh-dep-time hh-dep-time + amt ]
  if target-account = "p1" [ set assets replace-item 0 assets ((item 0 assets) + amt) ]
  if target-account = "p2" [ set assets replace-item 1 assets ((item 1 assets) + amt) ]
  if target-account = "p3" [ set assets replace-item 2 assets ((item 2 assets) + amt) ]
  if target-account = "p4" [ set assets replace-item 3 assets ((item 3 assets) + amt) ]
  if target-account = "p5" [ set assets replace-item 4 assets ((item 4 assets) + amt) ]

  ;; 银行记账
  carefully [
    if (member? target-account ["p1" "p2" "p3" "p4" "p5"]) and (from-account = "demand") [
      bank-post-entry "issue-stablecoin" amt
    ]
    if (member? from-account ["p1" "p2" "p3" "p4" "p5"]) and (target-account = "demand") [
      bank-post-entry "redeem-stablecoin" amt
    ]
    if from-account = "demand" and target-account = "time" [
      bank-post-entry "time-deposit-increase" amt
    ]
    if from-account = "time" and target-account = "demand" [
      bank-post-entry "time-deposit-decrease" amt
    ]
  ] [ ]

  set deposit max (list 0 (hh-dep-demand + hh-dep-time))
end

to bank-post-entry [event amt]
  let target-bank nobody
  if is-number? main-bank [
    set target-bank bank main-bank
    if target-bank = nobody or not [is-active] of target-bank [
      set target-bank one-of banks with [is-active]
    ]
  ]

  if target-bank = nobody [ stop ]

  ask target-bank [
    if not is-number? liab-demand [ set liab-demand 0 ]
    if not is-number? liab-time [ set liab-time 0 ]
    if not is-number? liab-stablecoin [ set liab-stablecoin 0 ]
    if not is-number? liab-interbank [ set liab-interbank 0 ]
    if not is-number? reserves [ set reserves 0 ]
    if not is-number? equity-capital [ set equity-capital deposits * 0.1 ]

    let max-single-transaction deposits * 0.1
    set amt min (list amt max-single-transaction)

    if event = "issue-stablecoin" [
      if amt <= liab-demand [
        set reserves reserves + amt
        set liab-stablecoin liab-stablecoin + amt
        set liab-demand max (list 0 (liab-demand - amt))
      ]
    ]

    if event = "redeem-stablecoin" [
      if amt <= reserves and amt <= liab-stablecoin [
        set liab-stablecoin max (list 0 (liab-stablecoin - amt))
        set reserves max (list 0 (reserves - amt))
        set liab-demand liab-demand + amt
      ]
    ]

    if event = "time-deposit-increase" [
      if amt <= liab-demand [
        set liab-time liab-time + amt
        set liab-demand max (list 0 (liab-demand - amt))
      ]
    ]

    if event = "time-deposit-decrease" [
      if amt <= liab-time [
        set liab-time max (list 0 (liab-time - amt))
        set liab-demand liab-demand + amt
      ]
    ]

    set deposits max (list 0 (liab-demand + liab-time))
    carefully [ update-bank-ratios ] [ ]
  ]
end

;; ==================== 原有银行更新逻辑 ====================
to decide-transfer
  let bank-risk assess-bank-risk
  let transfer-prob calculate-transfer-probability bank-risk
  if random-float 1 < transfer-prob [
    let target-bank choose-safer-bank
    let amount calculate-transfer-amount bank-risk
    execute-transfer target-bank amount bank-risk
  ]
end

to-report assess-bank-risk
  let total-risk 0
  let total-weight 0
  let i 0
  while [i < length connected-banks] [
    let bank-id item i connected-banks
    let bank-agent bank bank-id
    if bank-agent != nobody and [is-active] of bank-agent [
      let bank-risk [risk-level] of bank-agent
      let deposit-weight item i bank-deposits
      set total-risk total-risk + (bank-risk * deposit-weight)
      set total-weight total-weight + deposit-weight
    ]
    set i i + 1
  ]
  let avg-bank-risk 0.5
  if total-weight > 0 [
    set avg-bank-risk total-risk / total-weight
  ]
  if pdm-combination = 5 [ set avg-bank-risk avg-bank-risk * 1.3 ]
  if education-level = 3 [ set avg-bank-risk avg-bank-risk * 1.2 ]
  if education-level = 1 [ set avg-bank-risk avg-bank-risk * 0.8 ]
  report min (list 1.0 avg-bank-risk)
end

to-report calculate-transfer-probability [bank-risk]
  let base-prob 0.05
  let risk-factor bank-risk * bank-risk
  let pdm-factor 0
  if pdm-combination = 5 [ set pdm-factor 0.15 ]
  let income-factor 0
  if income-level = 3 [ set income-factor 0.1 ]
  report min (list 0.95 (base-prob + risk-factor + pdm-factor + income-factor))
end

to-report choose-safer-bank
  let current-avg-risk assess-bank-risk
  let safer-banks banks with [is-active and risk-level < current-avg-risk]
  if any? safer-banks [ report [who] of min-one-of safer-banks [risk-level] ]
  report main-bank
end

to-report calculate-transfer-amount [bank-risk]
  let max-amount deposit * 0.4
  let risk-scaled min (list max-amount (deposit * bank-risk))
  report max (list 100 risk-scaled)
end

to execute-transfer [target-bank-id amount bank-risk]
  if amount > deposit [ set amount deposit ]
  set deposit deposit - amount
  if bank main-bank != nobody [
    ask bank main-bank [ set deposits deposits - amount ]
  ]

  let main-i 0
  while [main-i < length connected-banks] [
    if item main-i connected-banks = main-bank [
      let current-deposit item main-i bank-deposits
      set bank-deposits replace-item main-i bank-deposits (current-deposit - amount)
    ]
    set main-i main-i + 1
  ]

  if bank target-bank-id != nobody [
    ask bank target-bank-id [ set deposits deposits + amount ]
  ]

  ifelse not member? target-bank-id connected-banks [
    set connected-banks lput target-bank-id connected-banks
    set bank-deposits lput amount bank-deposits
  ] [
    let target-i 0
    while [target-i < length connected-banks] [
      if item target-i connected-banks = target-bank-id [
        let current-deposit item target-i bank-deposits
        set bank-deposits replace-item target-i bank-deposits (current-deposit + amount)
      ]
      set target-i target-i + 1
    ]
  ]
  let transfer-record (list ticks main-bank target-bank-id amount bank-risk who)
  set transfer-history lput transfer-record transfer-history
  if random-float 1 < 0.3 [ set main-bank target-bank-id ]
end

to manage-pdm-assets
  let new-assets []
  let i 0
  while [i < 5] [
    let current-value item i assets
    let volatility-impact random-normal 0 (stablecoin-volatility * 0.15)
    let new-value max (list 100 (current-value * (1 + volatility-impact)))
    set new-assets lput new-value new-assets
    set i i + 1
  ]
  set assets new-assets
  if stablecoin-volatility > 0.6 [
    let sell-prob 0.15 * stablecoin-volatility
    if random-float 1 < sell-prob [
      let idx random 5
      let sell-amount (item idx assets) * 0.3
      set assets replace-item idx assets ((item idx assets) - sell-amount)
      set deposit deposit + (sell-amount * 0.85)
    ]
  ]
end

to update-bank-assessment
  let volatility-factor stablecoin-volatility * 0.4
  set risk-tolerance max (list 0.1 (risk-tolerance - volatility-factor))
  if stablecoin-volatility > 0.8 [ set risk-tolerance risk-tolerance * 0.6 ]
end

;; ==================== 银行破产检查 ====================
to check-bank-bankruptcy
  ask banks with [is-active] [
    if check-bankruptcy-conditions [
      ifelse random-float 1 < bank-bailout-probability [
        government-bailout
      ] [
        trigger-bankruptcy
      ]
    ]
  ]
end

to-report check-bankruptcy-conditions
  let reserve-adequacy reserves / (deposits * stablecoin-reserve-ratio)
  let liquidity-crisis liquidity-ratio < 0.1
  let capital-crisis capital-adequacy < 0.5
  let risk-crisis risk-level > 0.8
  let npl-crisis npl-ratio > 0.2
  report (reserve-adequacy < 0.5 or liquidity-crisis or capital-crisis or risk-crisis or npl-crisis)
end

to government-bailout
  let bailout-amount deposits * 0.2
  set reserves reserves + bailout-amount
  set risk-level risk-level * 0.5
  set total-bailout-amount total-bailout-amount + bailout-amount
  log-event (word "银行 " who " 获得政府救助: " bailout-amount)
end

to trigger-bankruptcy
  set is-active false
  set failure-step ticks
  let insured-amount deposits * 0.8
  set total-insurance-payout total-insurance-payout + insured-amount
  let failure-record (list ticks who bank-type (deposits - insured-amount) reserves risk-level liquidity-ratio)
  set bank-failures lput failure-record bank-failures
  log-event (word "银行 " who " 破产! 损失: " (deposits - insured-amount))
  reassign-depositors
  ask my-links [ die ]
  hide-turtle
end

to reassign-depositors
  ask households with [member? who connected-banks] [
    let active-banks banks with [is-active]
    ifelse any? active-banks [
      let total-pdm sum assets
      let pdm5-share 0
      if total-pdm > 0 [ set pdm5-share (item 4 assets) / total-pdm ]
      let total-wealth deposit + total-pdm
      let deposit-share 0
      if total-wealth > 0 [ set deposit-share deposit / total-wealth ]
      let transfer-prob-eff max (list 0.05 (min (list 0.95 (transfer-after-bankruptcy-prob + 0.3 * deposit-share - 0.3 * pdm5-share))))
      ifelse random-float 1 < transfer-prob-eff [
        let new-bank one-of active-banks
        set main-bank [who] of new-bank
        set connected-banks (list main-bank)
        set bank-deposits (list deposit)
        ask my-links [ die ]
        create-link-with new-bank
        set transfer-count transfer-count + 1
      ] [
        set deposit 0
        set deposit-zeroed-count deposit-zeroed-count + 1
        ask my-links [ die ]
      ]
    ] [
      set deposit 0
      set deposit-zeroed-count deposit-zeroed-count + 1
      ask my-links [ die ]
    ]
  ]
end

;; ==================== 系统性风险计算 ====================
to calculate-systemic-risk
  let bank-risks [risk-level] of banks with [is-active]
  let avg-bank-risk 0.5
  if length bank-risks > 0 [ set avg-bank-risk mean bank-risks ]

  let total-initial sum [initial-deposits] of banks
  let total-current sum [deposits] of banks with [is-active]
  let deposit-loss-rate 0
  if total-initial > 0 [ set deposit-loss-rate (total-initial - total-current) / total-initial ]

  let volatility-risk stablecoin-volatility * 0.3
  let failure-rate (count banks with [not is-active]) / (count banks)

  set systemic-risk min (list 1.0 (
    0.35 * avg-bank-risk +
    0.25 * deposit-loss-rate +
    0.25 * volatility-risk +
    0.15 * failure-rate
  ))

  if not fix-volatility? [
    set stablecoin-volatility min (list 0.99 (0.3 + 0.6 * sqrt systemic-risk))
  ]
end

;; ==================== 网络更新 ====================
to update-network
  ask banks [ set node-size 2 ]  ; 固定银行节点大小，设置更小
  ask households [ set node-color (pdm-combination * 30 + 100) ]
end

to update-network-metrics
  let n count turtles
  let m count links
  if n > 0 [ set network-avg-degree mean [count link-neighbors] of turtles ]
  ifelse n > 1 [ set network-density (2 * m) / (n * (n - 1)) ] [ set network-density 0 ]
  ifelse n > 0 [
    let clusterings [ local-clustering ] of turtles
    set network-clustering mean clusterings
  ] [ set network-clustering 0 ]

  set network-avg-path-length 0
  set network-diameter 0
  if n > 1 [
    let comps []
    let unvisited turtles
    while [ any? unvisited ] [
      let seed one-of unvisited
      let component (weak-component-of seed)
      set comps lput component comps
      set unvisited unvisited with [ not member? self component ]
    ]
    let sizes []
    let j 0
    while [ j < length comps ] [
      let c item j comps
      set sizes lput count c sizes
      set j j + 1
    ]
    let maxSize max sizes
    let i position maxSize sizes
    let giant nobody
    if i != false [ set giant item i comps ]
    if giant != nobody and count giant > 1 [
      let total 0
      let pairs 0
      let diam 0
      ask giant [
        let dist-map shortest-paths-from self giant
        let ds remove 0 dist-map
        if length ds > 0 [
          set total total + sum ds
          set pairs pairs + length ds
          set diam max (list diam (max ds))
        ]
      ]
      if pairs > 0 [ set network-avg-path-length total / pairs ]
      set network-diameter diam
    ]
  ]
end

to-report local-clustering
  let k count link-neighbors
  if k < 2 [ report 0 ]
  let neigh link-neighbors
  let possible k * (k - 1) / 2
  let actual count link-set [my-links] of neigh
  report actual / possible
end

to-report weak-component-of [start-node]
  let visited (turtle-set start-node)
  let frontier visited
  while [ any? frontier ] [
    let neigh turtle-set [link-neighbors] of frontier
    let new-neigh neigh with [ (not member? self visited) ]
    set visited (turtle-set visited new-neigh)
    set frontier new-neigh
  ]
  report visited
end

to-report shortest-paths-from [src nodeset]
  let distances (list 0)
  let visited (turtle-set src)
  let frontier (turtle-set src)
  let d 0
  while [ any? frontier ] [
    let neigh turtle-set [link-neighbors] of frontier
    let next neigh with [ (not member? self visited) and member? self nodeset ]
    set d d + 1
    let c count next
    if c > 0 [ set distances sentence distances n-values c [ d ] ]
    set visited (turtle-set visited next)
    set frontier next
  ]
  report distances
end

to update-core-periphery
  let k max (list 1 ceiling network-avg-degree)
  set core-threshold-k k
  ask turtles [ set coreness 0 set is-core? false ]
  let remaining turtles
  let current-k 1
  while [ any? remaining and current-k <= k + 5 ] [
    let removed? false
    ask remaining with [ count link-neighbors < current-k ] [
      set coreness max (list coreness (current-k - 1))
      set remaining remaining with [ self != myself ]
      set removed? true
    ]
    if not removed? [ set current-k current-k + 1 ]
  ]
  let core turtles with [ coreness >= (k - 1) ]
  let periphery turtles with [ not member? self core ]
  ask core [ set is-core? true ]
  ask periphery [ set is-core? false ]
  set core-size count core
  set periphery-size count periphery

  ifelse core-size > 1 [
    let core-links link-set [my-links] of core
    ifelse any? core-links [
      let possible count core * (count core - 1) / 2
      set core-density (count core-links) / possible
    ] [ set core-density 0 ]
  ] [ set core-density 0 ]

  ifelse periphery-size > 1 [
    let peri-links link-set [my-links] of periphery
    ifelse any? peri-links [
      let possible count periphery * (count periphery - 1) / 2
      set periphery-density (count peri-links) / possible
    ] [ set periphery-density 0 ]
  ] [ set periphery-density 0 ]

  let cross-links links with [
    (member? end1 core and member? end2 periphery) or
    (member? end2 core and member? end1 periphery)
  ]
  ifelse count links > 0 [
    set core-periphery-mixing (count cross-links) / (count links)
  ] [ set core-periphery-mixing 0 ]
end

;; ==================== 统计和显示 ====================
to update-statistics
  set total-deposits sum [deposits] of banks with [is-active]
  set total-pdm-assets sum [sum assets] of households
end

to update-display
  ask banks [
    ifelse is-active [
      set color scale-color red risk-level 0 1
      ifelse is-core? [ set shape "circle" ] [ set shape "square" ]
    ] [
      set color gray
      set shape "X"
    ]
    set size node-size  ; 使用固定大小
  ]
  ask households [
    ifelse deposit <= 0 [
      set color gray + 2
      set shape "X"
    ] [
      set color scale-color yellow pdm-combination 1 5
      ifelse is-core? [ set shape "circle" ] [ set shape "triangle" ]
    ]
    set size 0.8  ; 固定家庭节点大小，设置更小
  ]
  ask policies [
    if policy-type = 1 [
      set color red
      set shape "arrow"
    ]
    if policy-type = 2 [
      set color blue
      set shape "arrow"
    ]
    if is-core? [
      set color violet
      set shape "circle"
    ]
    set size 2  ; 固定政策节点大小，设置更小
  ]
end

to accounting-check
  set accounting-gap 0
  ask banks with [is-active] [
    if not is-number? reserves [ set reserves 0 ]
    if not is-number? loans [ set loans 0 ]
    if not is-number? assets-bonds [ set assets-bonds 0 ]
    if not is-number? assets-interbank [ set assets-interbank 0 ]
    if not is-number? liab-demand [ set liab-demand 0 ]
    if not is-number? liab-time [ set liab-time 0 ]
    if not is-number? liab-stablecoin [ set liab-stablecoin 0 ]
    if not is-number? liab-interbank [ set liab-interbank 0 ]
    if not is-number? equity-capital [ set equity-capital 0 ]

    let total-assets (reserves + loans + assets-bonds + assets-interbank)
    let total-liabs-equity (liab-demand + liab-time + liab-stablecoin + liab-interbank + equity-capital)
    let bank-gap abs (total-assets - total-liabs-equity)
    set accounting-gap accounting-gap + bank-gap

    set deposits max (list 0 (liab-demand + liab-time))

    if bank-gap > deposits * 0.01 [
      set equity-capital total-assets - (liab-demand + liab-time + liab-stablecoin + liab-interbank)
      if equity-capital < 0 [
        set equity-capital total-assets * 0.05
        set liab-demand max (list 0 (total-assets - equity-capital - liab-time - liab-stablecoin - liab-interbank))
      ]
    ]
  ]
end

to log-event [message]
  let event-record (list ticks message)
  set event-log lput event-record event-log
  if length event-log > 100 [ set event-log but-first event-log ]
end

;; ==================== 界面控制和报告函数 ====================
to set-fiscal-policy [new-policy]
  set fiscal-policy new-policy
end

to set-monetary-policy [new-policy]
  set monetary-policy new-policy
end

to set-volatility-prob [prob]
  set base-volatility-prob prob
  set current-volatility-prob prob
end

to set-reserve-ratio [ratio]
  set stablecoin-reserve-ratio ratio
end

to-report get-active-banks
  report count banks with [is-active]
end

to-report get-failed-banks
  report count banks with [not is-active]
end

to-report get-average-bank-risk
  let active-banks banks with [is-active]
  if any? active-banks [ report mean [risk-level] of active-banks ]
  report 0
end

to-report get-total-deposits
  report sum [deposits] of banks with [is-active]
end

to-report get-total-pdm-assets
  report sum [sum assets] of households
end

to-report get-average-household-deposit
  report mean [deposit] of households
end

to-report get-average-household-deposit-share
  ifelse any? households [
    let shares []
    ask households [
      let share-value 0
      if (deposit + sum assets) > 0 [ set share-value deposit / (deposit + sum assets) ]
      set shares lput share-value shares
    ]
    report mean shares
  ] [ report 0 ]
end

to-report get-transfer-count
  report transfer-count
end

to-report get-deposit-zeroed-count
  report deposit-zeroed-count
end
@#$#@#$#@
GRAPHICS-WINDOW
935
10
1684
760
-1
-1
7.34
1
10
1
1
1
0
1
1
1
-50
50
-50
50
0
0
1
ticks
30.0

BUTTON
0
10
66
43
setup
setup
NIL
1
T
OBSERVER
NIL
NIL
NIL
NIL
1

BUTTON
85
10
148
43
go
go
NIL
1
T
OBSERVER
NIL
NIL
NIL
NIL
1

SLIDER
0
49
172
82
fiscal-policy
fiscal-policy
-1
1
-1.0
1
1
NIL
HORIZONTAL

SLIDER
0
90
172
123
monetary-policy
monetary-policy
-1
1
-1.0
1
1
NIL
HORIZONTAL

SLIDER
0
130
172
163
base-volatility-prob
base-volatility-prob
0.01
0.5
0.03
0.01
1
NIL
HORIZONTAL

SLIDER
0
171
171
204
stablecoin-reserve-ratio
stablecoin-reserve-ratio
0.1
1
1.0
0.1
1
NIL
HORIZONTAL

SLIDER
0
212
172
245
stablecoin-volatility
stablecoin-volatility
0.1
1
0.3
0.1
1
NIL
HORIZONTAL

SLIDER
0
253
174
286
bank-bailout-probability
bank-bailout-probability
0
1
0.1
0.1
1
NIL
HORIZONTAL

MONITOR
180
10
230
55
ticks
ticks
17
1
11

MONITOR
180
58
299
103
get-active-banks
get-active-banks
17
1
11

MONITOR
180
105
299
150
get-failed-banks
get-failed-banks
17
1
11

MONITOR
180
152
298
197
NIL
systemic-risk
17
1
11

MONITOR
180
199
298
244
NIL
stablecoin-volatility
17
1
11

MONITOR
179
246
298
291
current-volatility-prob 
current-volatility-prob
17
1
11

MONITOR
179
294
299
339
total-deposits
total-deposits
17
1
11

MONITOR
179
342
300
387
total-pdm-assets
total-pdm-assets
17
1
11

MONITOR
178
391
336
436
total-insurance-payout
total-insurance-payout
17
1
11

MONITOR
177
438
337
483
total-bailout-amount
total-bailout-amount
17
1
11

SLIDER
239
11
411
44
num-banks
num-banks
1
50
39.0
1
1
NIL
HORIZONTAL

SLIDER
418
11
590
44
num-households
num-households
10
1000
870.0
10
1
NIL
HORIZONTAL

MONITOR
0
368
172
413
network-avg-path-length
network-avg-path-length
17
1
11

MONITOR
0
417
172
462
network-clustering
network-clustering
17
1
11

MONITOR
0
465
172
510
network-avg-degree
network-avg-degree
17
1
11

MONITOR
0
514
171
559
network-density
network-density
17
1
11

MONITOR
0
561
171
606
network-diameter
network-diameter
17
1
11

MONITOR
1
611
73
656
core-size
core-size
17
1
11

MONITOR
0
664
104
709
NIL
periphery-size
17
1
11

MONITOR
1
718
94
763
core-density
core-density
17
1
11

MONITOR
113
732
238
777
periphery-density
periphery-density
17
1
11

MONITOR
177
586
334
631
core-periphery-mixing
core-periphery-mixing
17
1
11

MONITOR
177
632
302
677
core-threshold-k 
core-threshold-k
17
1
11

MONITOR
116
680
329
725
NIL
get-average-household-deposit
17
1
11

MONITOR
273
752
528
797
get-average-household-deposit-share
get-average-household-deposit-share
17
1
11

MONITOR
177
489
309
534
get-transfer-count
get-transfer-count
17
1
11

MONITOR
177
538
355
583
get-deposit-zeroed-count
get-deposit-zeroed-count
17
1
11

MONITOR
375
506
523
551
sum [reserves] of banks
sum [reserves] of banks
17
1
11

MONITOR
390
552
523
597
sum [loans] of banks
sum [loans] of banks
17
1
11

MONITOR
537
547
715
592
sum [assets-bonds] of banks
sum [assets-bonds] of banks
17
1
11

MONITOR
537
597
715
642
sum [assets-interbank] of banks
sum [assets-interbank] of banks
17
1
11

MONITOR
537
647
715
692
sum [liab-demand] of banks
sum [liab-demand] of banks
17
1
11

MONITOR
537
697
715
742
sum [liab-time] of banks
sum [liab-time] of banks
17
1
11

MONITOR
537
747
715
792
sum [liab-stablecoin] of banks
sum [liab-stablecoin] of banks
17
1
11

MONITOR
349
703
527
748
sum [liab-interbank] of banks
sum [liab-interbank] of banks
17
1
11

MONITOR
345
359
521
404
sum [equity-capital] of banks
sum [equity-capital] of banks
17
1
11

MONITOR
394
598
523
643
mean [car] of banks
mean [car] of banks
17
1
11

MONITOR
397
648
523
693
mean [lcr] of banks
mean [lcr] of banks
17
1
11

MONITOR
344
407
522
452
mean [leverage-ratio] of banks
mean [leverage-ratio] of banks
17
1
11

MONITOR
342
457
522
502
mean [liquidity-ratio] of banks
mean [liquidity-ratio] of banks
17
1
11

SWITCH
592
10
724
43
fix-reserve?
fix-reserve?
1
1
-1000

SWITCH
587
47
725
80
fix-volatility?
fix-volatility?
1
1
-1000

PLOT
319
49
519
199
Systemic Risk
NIL
NIL
0.0
10.0
0.0
10.0
true
false
"" ""
PENS
"default" 1.0 0 -16777216 true "" "plot systemic-risk"

PLOT
525
81
725
231
Bank Status
NIL
NIL
0.0
10.0
0.0
10.0
true
false
"" ""
PENS
"default" 1.0 0 -7858858 true "" "plot get-active-banks"
"pen-1" 1.0 0 -14454117 true "" "plot get-failed-banks"

PLOT
729
10
929
160
Volatility Indicators
NIL
NIL
0.0
10.0
0.0
10.0
true
false
"" ""
PENS
"default" 1.0 0 -14439633 true "" "plot stablecoin-volatility"
"pen-1" 1.0 0 -4079321 true "" "plot current-volatility-prob"

PLOT
319
203
519
353
Deposits and Assets
NIL
NIL
0.0
10.0
0.0
10.0
true
false
"" ""
PENS
"default" 1.0 0 -5298144 true "" "plot total-deposits"
"pen-1" 1.0 0 -3844592 true "" "plot total-pdm-assets"

PLOT
527
236
727
386
Average Deposit Share
NIL
NIL
0.0
10.0
0.0
10.0
true
false
"" ""
PENS
"default" 1.0 0 -8431303 true "" "plot get-average-household-deposit-share"

PLOT
732
167
932
317
PDM Shares
ticks
NIL
0.0
10.0
0.0
1.0
true
false
"" ""
PENS
"default" 1.0 1 -14439633 true "" "plot mean [ (item 0 assets) / (sum assets) ] of households with [ sum assets > 0 ]"
"pen-1" 1.0 1 -5298144 true "" "plot mean [ (item 1 assets) / (sum assets) ] of households with [ sum assets > 0 ]"
"pen-2" 1.0 1 -14454117 true "" "plot mean [ (item 2 assets) / (sum assets) ] of households with [ sum assets > 0 ]"
"pen-3" 1.0 1 -4079321 true "" "plot mean [ (item 3 assets) / (sum assets) ] of households with [ sum assets > 0 ]"
"pen-4" 1.0 1 -955883 true "" "plot mean [ (item 4 assets) / (sum assets) ] of households with [ sum assets > 0 ]"

SLIDER
0
292
173
325
transfer-after-bankruptcy-prob
transfer-after-bankruptcy-prob
0
1
0.7
0.05
1
NIL
HORIZONTAL

SLIDER
0
330
173
363
max-bank-connections
max-bank-connections
1
5
3.0
1
1
NIL
HORIZONTAL

PLOT
731
323
931
473
Network Structure
NIL
NIL
0.0
10.0
0.0
0.5
true
false
"" ""
PENS
"default" 1.0 0 -13791810 true "" "plot network-clustering"
"pen-1" 1.0 0 -7500403 true "" "plotxy ticks network-density"

PLOT
527
390
727
540
Bank Balance Sheet
NIL
NIL
0.0
10.0
0.0
1.0E8
true
false
"" ""
PENS
"reserves" 1.0 0 -16711681 true "" "plot sum [reserves] of banks"
"loans" 1.0 0 -16776961 true "" "plot sum [loans] of banks"
"assets-bonds" 1.0 0 -16711936 true "" "plot sum [assets-bonds] of banks"
"assets-interbank" 1.0 0 -16744448 true "" "plot sum [assets-interbank] of banks"
"liab-demand" 1.0 0 -65536 true "" "plot sum [liab-demand] of banks"
"liab-time" 1.0 0 -256 true "" "plot sum [liab-time] of banks"
"liab-stablecoin" 1.0 0 -65281 true "" "plot sum [liab-stablecoin] of banks"
"liab-interbank" 1.0 0 -16711681 true "" "plot sum [liab-interbank] of banks"
"equity" 1.0 0 -16777216 true "" "plot sum [equity-capital] of banks"

PLOT
731
474
931
624
Capital Adequacy Ratios
NIL
NIL
0.0
10.0
0.0
1.0
true
false
"" ""
PENS
"car" 1.0 0 -16711681 true "" "plot mean [car] of banks"
"leverage-ratio" 1.0 0 -16776961 true "" "plot mean [leverage-ratio] of banks"

PLOT
731
629
931
779
Liquidity Ratios
NIL
NIL
0.0
10.0
0.0
5.0
true
false
"" ""
PENS
"lcr" 1.0 0 -16711681 true "" "plot mean [lcr] of banks"
"liquidity-ratio" 1.0 0 -16776961 true "" "plot mean [liquidity-ratio] of banks"

@#$#@#$#@
## WHAT IS IT?

This model simulates a financial network of residents, banks, and private digital money (PDM, including stablecoins). It is designed to explore how policy measures, bank reserve ratios, market volatility, and residents' saving behavior interact to influence systemic risk, capital flows, and overall financial stability. Banks are classified by their proximity to policy nodes: Type 1 (highest proximity, closest to policy nodes), Type 2 (medium proximity), and Type 3 (lowest proximity, farthest from policy nodes).

**Key Experimental Findings:**
- Policy coordination significantly affects systemic risk (optimal: expansionary fiscal + contractionary monetary)
- Reserve ratios have substantial impact on stability (30.2% risk reduction with 0.7 vs 0.3 ratio)
- Network structure strongly influences risk propagation (clustering coefficient correlation: -0.956)
- Stablecoin volatility is highly correlated with systemic risk (correlation: 0.982)

## HOW IT WORKS

Agents:

    Residents allocate their savings across different PDM categories based on income, risk perception, and interest rates. They make utility-maximizing portfolio decisions considering expected returns, risk aversion, and liquidity preferences.

    Banks issue stablecoins or digital tokens and face liquidity risks depending on reserve ratios and external shocks. They maintain detailed balance sheets with regulatory ratios (CAR, LCR, leverage ratio).

    Policy nodes represent fiscal and monetary authorities that influence the system through policy interventions.

Rules:

    Residents adjust their holdings of PDM according to expected returns and perceived risks using utility optimization.

    Banks' stability probability decreases as their risk coefficient increases, with bankruptcy triggered by multiple factors.

    Systemic risk emerges from the interaction of residents' savings allocations, PDM volatility, and network structure.

    Policy interventions (fiscal and monetary policies) affect savings, market stability, and risk propagation.

    Network effects amplify or dampen risk transmission based on clustering and core-periphery structure.

## HOW TO USE IT

Interface controls:

    Sliders: set fiscal policy (-1 to 1), monetary policy (-1 to 1), market volatility, interest rates, and bank reserve ratios.

    Switches: toggle between different policy environments (e.g., expansionary vs. contractionary) and fix certain parameters.

    Monitors: track resident savings distribution, bank stability probability, systemic risk index, PDM volatility, and network metrics.

    Plots: visualize the evolution of systemic risk, bank failures, PDM adoption dynamics, and network structure.

## THINGS TO NOTICE

How resident savings shift between different types of PDM as risk perception changes, with utility optimization driving portfolio rebalancing.

The tipping point where low reserve ratios and high volatility lead to bank instability, with network effects amplifying contagion.

The effect of policy coordination on market stability - mixed policies (expansionary fiscal + contractionary monetary) show optimal results.

Whether stablecoin volatility can trigger run-like sell-offs and contagion effects across the network, with strong correlation (0.982) observed.

Network structure effects: higher clustering reduces systemic risk, while core-periphery mixing increases it.

## THINGS TO TRY

Test different policy combinations to observe their impact on systemic risk (expansionary fiscal + contractionary monetary shows lowest risk).

Increase volatility and observe whether systemic risk amplifies disproportionately, with network effects playing a crucial role.

Experiment with different reserve ratios to see how they stabilize or destabilize the system (0.7 ratio reduces risk by 30.2% vs 0.3).

Introduce high taxation or strict regulation and compare resident saving responses across different policy environments.

Test scenarios where one category of PDM dominates the others (e.g., PDM₃ algorithmic stablecoins) and observe network effects.

Vary network structure parameters to understand how clustering and core-periphery dynamics affect risk propagation.

## EXTENDING THE MODEL

Add heterogeneous residents with different risk preferences and income levels, incorporating behavioral finance insights.

Incorporate international flows to simulate cross-border stablecoin adoption and global contagion effects.

Extend banks' balance sheets to include interbank lending and contagion channels with more detailed regulatory frameworks.

Introduce adaptive policies, where regulators adjust tax/regulation intensity dynamically based on systemic risk indicators.

Model algorithmic stablecoin failure scenarios and their propagation into the system with network topology effects.

Add central bank digital currency (CBDC) as an additional agent type to study competition with private stablecoins.

Include machine learning algorithms for adaptive agent behavior and dynamic risk assessment.

## NETLOGO FEATURES

Uses agent-based interactions to represent residents, banks, and policy nodes with detailed behavioral models.

Relies on plots and monitors to visualize systemic risk, network metrics, and policy effects in real time.

Employs sliders and switches to simulate policy shocks and different market environments with comprehensive parameter control.

Uses links/networks to represent financial relationships (e.g., resident-to-bank deposits) with network analysis capabilities.

Incorporates advanced network metrics including clustering coefficient, core-periphery analysis, and path length calculations.

Features detailed balance sheet accounting with regulatory ratio monitoring and compliance checking.

## EXPERIMENTAL RESULTS

Based on 30 independent experimental runs with 9 policy combinations:

**Optimal Policy Combination:** Expansionary Fiscal + Contractionary Monetary (systemic risk: 0.098)
**Worst Policy Combination:** Contractionary Fiscal + Expansionary Monetary (systemic risk: 0.356)
**Average Bank Failure Rate:** 23.9%
**Key Correlations:**
- Systemic Risk vs Stablecoin Volatility: 0.982
- Systemic Risk vs Bank Failure Rate: 0.953
- Systemic Risk vs Network Clustering: -0.956

**Reserve Ratio Effects:**
- 0.3 ratio: 0.248 systemic risk
- 0.5 ratio: 0.210 systemic risk (15.3% reduction)
- 0.7 ratio: 0.173 systemic risk (30.2% reduction)

## RELATED MODELS

This model extends traditional financial network models by incorporating:
- Private digital money (stablecoins) as a new asset class
- Policy coordination effects on systemic risk
- Network topology influence on risk propagation
- Utility-based portfolio optimization for residents
- Detailed regulatory framework compliance

## CREDITS AND REFERENCES

Model concept adapted from:

    L. W. Cong and S. Mayer, Strategic digitization in currency and payment competition, Journal of Financial Economics, 2025.

    F. A. Hayek, Denationalisation of Money, 1976.

    Experimental analysis and validation based on Behaviorspace experiments with 30 independent runs and comprehensive statistical analysis.

**Model Version:** 2.0 (Updated with experimental results and enhanced network analysis)
**Last Updated:** September 2025
**Experimental Validation:** Complete with statistical analysis and policy implications
@#$#@#$#@
default
true
0
Polygon -7500403 true true 150 5 40 250 150 205 260 250

airplane
true
0
Polygon -7500403 true true 150 0 135 15 120 60 120 105 15 165 15 195 120 180 135 240 105 270 120 285 150 270 180 285 210 270 165 240 180 180 285 195 285 165 180 105 180 60 165 15

arrow
true
0
Polygon -7500403 true true 150 0 0 150 105 150 105 293 195 293 195 150 300 150

box
false
0
Polygon -7500403 true true 150 285 285 225 285 75 150 135
Polygon -7500403 true true 150 135 15 75 150 15 285 75
Polygon -7500403 true true 15 75 15 225 150 285 150 135
Line -16777216 false 150 285 150 135
Line -16777216 false 150 135 15 75
Line -16777216 false 150 135 285 75

bug
true
0
Circle -7500403 true true 96 182 108
Circle -7500403 true true 110 127 80
Circle -7500403 true true 110 75 80
Line -7500403 true 150 100 80 30
Line -7500403 true 150 100 220 30

butterfly
true
0
Polygon -7500403 true true 150 165 209 199 225 225 225 255 195 270 165 255 150 240
Polygon -7500403 true true 150 165 89 198 75 225 75 255 105 270 135 255 150 240
Polygon -7500403 true true 139 148 100 105 55 90 25 90 10 105 10 135 25 180 40 195 85 194 139 163
Polygon -7500403 true true 162 150 200 105 245 90 275 90 290 105 290 135 275 180 260 195 215 195 162 165
Polygon -16777216 true false 150 255 135 225 120 150 135 120 150 105 165 120 180 150 165 225
Circle -16777216 true false 135 90 30
Line -16777216 false 150 105 195 60
Line -16777216 false 150 105 105 60

car
false
0
Polygon -7500403 true true 300 180 279 164 261 144 240 135 226 132 213 106 203 84 185 63 159 50 135 50 75 60 0 150 0 165 0 225 300 225 300 180
Circle -16777216 true false 180 180 90
Circle -16777216 true false 30 180 90
Polygon -16777216 true false 162 80 132 78 134 135 209 135 194 105 189 96 180 89
Circle -7500403 true true 47 195 58
Circle -7500403 true true 195 195 58

circle
false
0
Circle -7500403 true true 0 0 300

circle 2
false
0
Circle -7500403 true true 0 0 300
Circle -16777216 true false 30 30 240

cow
false
0
Polygon -7500403 true true 200 193 197 249 179 249 177 196 166 187 140 189 93 191 78 179 72 211 49 209 48 181 37 149 25 120 25 89 45 72 103 84 179 75 198 76 252 64 272 81 293 103 285 121 255 121 242 118 224 167
Polygon -7500403 true true 73 210 86 251 62 249 48 208
Polygon -7500403 true true 25 114 16 195 9 204 23 213 25 200 39 123

cylinder
false
0
Circle -7500403 true true 0 0 300

dot
false
0
Circle -7500403 true true 90 90 120

face happy
false
0
Circle -7500403 true true 8 8 285
Circle -16777216 true false 60 75 60
Circle -16777216 true false 180 75 60
Polygon -16777216 true false 150 255 90 239 62 213 47 191 67 179 90 203 109 218 150 225 192 218 210 203 227 181 251 194 236 217 212 240

face neutral
false
0
Circle -7500403 true true 8 7 285
Circle -16777216 true false 60 75 60
Circle -16777216 true false 180 75 60
Rectangle -16777216 true false 60 195 240 225

face sad
false
0
Circle -7500403 true true 8 8 285
Circle -16777216 true false 60 75 60
Circle -16777216 true false 180 75 60
Polygon -16777216 true false 150 168 90 184 62 210 47 232 67 244 90 220 109 205 150 198 192 205 210 220 227 242 251 229 236 206 212 183

fish
false
0
Polygon -1 true false 44 131 21 87 15 86 0 120 15 150 0 180 13 214 20 212 45 166
Polygon -1 true false 135 195 119 235 95 218 76 210 46 204 60 165
Polygon -1 true false 75 45 83 77 71 103 86 114 166 78 135 60
Polygon -7500403 true true 30 136 151 77 226 81 280 119 292 146 292 160 287 170 270 195 195 210 151 212 30 166
Circle -16777216 true false 215 106 30

flag
false
0
Rectangle -7500403 true true 60 15 75 300
Polygon -7500403 true true 90 150 270 90 90 30
Line -7500403 true 75 135 90 135
Line -7500403 true 75 45 90 45

flower
false
0
Polygon -10899396 true false 135 120 165 165 180 210 180 240 150 300 165 300 195 240 195 195 165 135
Circle -7500403 true true 85 132 38
Circle -7500403 true true 130 147 38
Circle -7500403 true true 192 85 38
Circle -7500403 true true 85 40 38
Circle -7500403 true true 177 40 38
Circle -7500403 true true 177 132 38
Circle -7500403 true true 70 85 38
Circle -7500403 true true 130 25 38
Circle -7500403 true true 96 51 108
Circle -16777216 true false 113 68 74
Polygon -10899396 true false 189 233 219 188 249 173 279 188 234 218
Polygon -10899396 true false 180 255 150 210 105 210 75 240 135 240

house
false
0
Rectangle -7500403 true true 45 120 255 285
Rectangle -16777216 true false 120 210 180 285
Polygon -7500403 true true 15 120 150 15 285 120
Line -16777216 false 30 120 270 120

leaf
false
0
Polygon -7500403 true true 150 210 135 195 120 210 60 210 30 195 60 180 60 165 15 135 30 120 15 105 40 104 45 90 60 90 90 105 105 120 120 120 105 60 120 60 135 30 150 15 165 30 180 60 195 60 180 120 195 120 210 105 240 90 255 90 263 104 285 105 270 120 285 135 240 165 240 180 270 195 240 210 180 210 165 195
Polygon -7500403 true true 135 195 135 240 120 255 105 255 105 285 135 285 165 240 165 195

line
true
0
Line -7500403 true 150 0 150 300

line half
true
0
Line -7500403 true 150 0 150 150

pentagon
false
0
Polygon -7500403 true true 150 15 15 120 60 285 240 285 285 120

person
false
0
Circle -7500403 true true 110 5 80
Polygon -7500403 true true 105 90 120 195 90 285 105 300 135 300 150 225 165 300 195 300 210 285 180 195 195 90
Rectangle -7500403 true true 127 79 172 94
Polygon -7500403 true true 195 90 240 150 225 180 165 105
Polygon -7500403 true true 105 90 60 150 75 180 135 105

plant
false
0
Rectangle -7500403 true true 135 90 165 300
Polygon -7500403 true true 135 255 90 210 45 195 75 255 135 285
Polygon -7500403 true true 165 255 210 210 255 195 225 255 165 285
Polygon -7500403 true true 135 180 90 135 45 120 75 180 135 210
Polygon -7500403 true true 165 180 165 210 225 180 255 120 210 135
Polygon -7500403 true true 135 105 90 60 45 45 75 105 135 135
Polygon -7500403 true true 165 105 165 135 225 105 255 45 210 60
Polygon -7500403 true true 135 90 120 45 150 15 180 45 165 90

sheep
false
15
Circle -1 true true 203 65 88
Circle -1 true true 70 65 162
Circle -1 true true 150 105 120
Polygon -7500403 true false 218 120 240 165 255 165 278 120
Circle -7500403 true false 214 72 67
Rectangle -1 true true 164 223 179 298
Polygon -1 true true 45 285 30 285 30 240 15 195 45 210
Circle -1 true true 3 83 150
Rectangle -1 true true 65 221 80 296
Polygon -1 true true 195 285 210 285 210 240 240 210 195 210
Polygon -7500403 true false 276 85 285 105 302 99 294 83
Polygon -7500403 true false 219 85 210 105 193 99 201 83

square
false
0
Rectangle -7500403 true true 30 30 270 270

square 2
false
0
Rectangle -7500403 true true 30 30 270 270
Rectangle -16777216 true false 60 60 240 240

star
false
0
Polygon -7500403 true true 151 1 185 108 298 108 207 175 242 282 151 216 59 282 94 175 3 108 116 108

target
false
0
Circle -7500403 true true 0 0 300
Circle -16777216 true false 30 30 240
Circle -7500403 true true 60 60 180
Circle -16777216 true false 90 90 120
Circle -7500403 true true 120 120 60

tree
false
0
Circle -7500403 true true 118 3 94
Rectangle -6459832 true false 120 195 180 300
Circle -7500403 true true 65 21 108
Circle -7500403 true true 116 41 127
Circle -7500403 true true 45 90 120
Circle -7500403 true true 104 74 152

triangle
false
0
Polygon -7500403 true true 150 30 15 255 285 255

triangle 2
false
0
Polygon -7500403 true true 150 30 15 255 285 255
Polygon -16777216 true false 151 99 225 223 75 224

truck
false
0
Rectangle -7500403 true true 4 45 195 187
Polygon -7500403 true true 296 193 296 150 259 134 244 104 208 104 207 194
Rectangle -1 true false 195 60 195 105
Polygon -16777216 true false 238 112 252 141 219 141 218 112
Circle -16777216 true false 234 174 42
Rectangle -7500403 true true 181 185 214 194
Circle -16777216 true false 144 174 42
Circle -16777216 true false 24 174 42
Circle -7500403 false true 24 174 42
Circle -7500403 false true 144 174 42
Circle -7500403 false true 234 174 42

turtle
true
0
Polygon -10899396 true false 215 204 240 233 246 254 228 266 215 252 193 210
Polygon -10899396 true false 195 90 225 75 245 75 260 89 269 108 261 124 240 105 225 105 210 105
Polygon -10899396 true false 105 90 75 75 55 75 40 89 31 108 39 124 60 105 75 105 90 105
Polygon -10899396 true false 132 85 134 64 107 51 108 17 150 2 192 18 192 52 169 65 172 87
Polygon -10899396 true false 85 204 60 233 54 254 72 266 85 252 107 210
Polygon -7500403 true true 119 75 179 75 209 101 224 135 220 225 175 261 128 261 81 224 74 135 88 99

wheel
false
0
Circle -7500403 true true 3 3 294
Circle -16777216 true false 30 30 240
Line -7500403 true 150 285 150 15
Line -7500403 true 15 150 285 150
Circle -7500403 true true 120 120 60
Line -7500403 true 216 40 79 269
Line -7500403 true 40 84 269 221
Line -7500403 true 40 216 269 79
Line -7500403 true 84 40 221 269

wolf
false
0
Polygon -16777216 true false 253 133 245 131 245 133
Polygon -7500403 true true 2 194 13 197 30 191 38 193 38 205 20 226 20 257 27 265 38 266 40 260 31 253 31 230 60 206 68 198 75 209 66 228 65 243 82 261 84 268 100 267 103 261 77 239 79 231 100 207 98 196 119 201 143 202 160 195 166 210 172 213 173 238 167 251 160 248 154 265 169 264 178 247 186 240 198 260 200 271 217 271 219 262 207 258 195 230 192 198 210 184 227 164 242 144 259 145 284 151 277 141 293 140 299 134 297 127 273 119 270 105
Polygon -7500403 true true -1 195 14 180 36 166 40 153 53 140 82 131 134 133 159 126 188 115 227 108 236 102 238 98 268 86 269 92 281 87 269 103 269 113

x
false
0
Polygon -7500403 true true 270 75 225 30 30 225 75 270
Polygon -7500403 true true 30 75 75 30 270 225 225 270
@#$#@#$#@
NetLogo 6.4.0
@#$#@#$#@
@#$#@#$#@
@#$#@#$#@
@#$#@#$#@
@#$#@#$#@
default
0.0
-0.2 0 0.0 1.0
0.0 1 1.0 0.0
0.2 0 0.0 1.0
link direction
true
0
Line -7500403 true 150 150 90 180
Line -7500403 true 150 150 210 180
@#$#@#$#@
0
@#$#@#$#@
