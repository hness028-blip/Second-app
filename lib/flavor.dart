// One code, two apps: Second (default) and Mehfil (the new VIBE app, built with --dart-define=APP=vibe).
const kAppId = String.fromEnvironment('APP', defaultValue: 'second');
const bool kVibe = kAppId == 'vibe';
const bool kLudo = kAppId == 'ludo'; // AFFI Ludo: the games in front, the voice rooms behind them
const String kAppName = kLudo ? 'AFFI Ludo' : kVibe ? 'Mehfil' : 'AFFI Voice Chat'; // the name people see (owner 23 Dec; it was Second)

/// VIBE coins are 10x cheaper than Second gold (VIBE: US$1 = 14,000 coins, Second: US$1 = 1,400 gold),
/// so every price in VIBE is 10x the number.
const int kCoinX = kVibe ? 10 : 1;
const String kCoinName = kLudo ? 'diamonds' : kVibe ? 'coins' : 'gold';
