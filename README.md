# 智析股訊（Stock Signal App）— Flutter Android 股票技術分析應用程式

一款專為港股及美股打造的 **Flutter Android** 全指標技術分析與入市／出市訊號 App，無需登入、打開即用。

## 核心功能

- **港美股搜尋與自選股監控**：支援港股代碼自動補零（如輸入 `700` 自動解析為 `0700.HK`）及美股（`AAPL`、`NVDA`、`TSLA` 等），串接免費 Yahoo Finance 介面，並在離線或限流時自動無縫切換至內置 14 隻熱門港美股模擬數據。
- **23 項主流技術分析指標 + K 線型態識別**：
  - **趨勢類 (8)**：SMA (5/10/20/50/100/200)、EMA (12/26/50/200)、WMA/HMA、MACD (12,26,9)、ADX/DMI (14)、Parabolic SAR、Ichimoku 一目均衡表、SuperTrend
  - **動能類 (7)**：RSI (6/14 + 背馳偵測)、KDJ (9,3,3)、Williams %R (14)、CCI (20)、ROC (12)、Awesome Oscillator (AO)、MFI (14)
  - **波動通道類 (4)**：Bollinger Bands (20,2σ)、ATR (14)、Keltner / TTM Squeeze、Donchian Channel (20)
  - **成交量類 (4)**：成交量均線與量比、OBV 能量潮、VWAP、CMF (20)
  - **K 線反轉型態**：陽/陰吞噬、錘子線、射擊之星、晨星/暮星、十字星
- **入市／出市綜合決策與 ATR 風控**：五級決策（強力入市 → 強力出市）、-100 至 +100 綜合評分、信心指數、市況識別（趨勢市 vs. 震盪市），以及基於 ATR(14) 的建議入市區間、止蝕位與分批止賺目標。
- **互動式 K 線與多副圖引擎**：自研 60fps `CustomPainter`，支援主圖指標疊加、8 種副圖切換、歷史買賣點（B/S）標記、縮放拖曳與長按十字線查價。
- **無前視偏差歷史回測**：模擬第 `t` 日收市出訊號、第 `t+1` 日開盤成交，扣除手續費與可選 ATR 止蝕／止賺，繪製策略 vs. 買入持有資金曲線對比。
- **自訂策略權重與本機持久化**：4 套風格預設（均衡綜合、短線波段、中長線趨勢、超買超賣反轉）、類別權重滑桿、24 項指標獨立開關、港美／中台漲跌配色切換，全數儲存在裝置本機。

## 快速執行與建置（需具網絡連線）

```bash
cd stock_signal_app
flutter pub get
flutter test
flutter run          # 於 Android 模擬器或實機執行
flutter build apk --release
```

## 離線核心演算法驗證

```bash
dart run stock_signal_app/tool/verify_engine.dart
```

> **免責聲明**：本應用程式之技術分析評分、入市／出市訊號與歷史回測結果僅供技術研究與學習參考，不構成任何投資建議。
