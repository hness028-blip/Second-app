# LOCKED - never remove these (owner's rule, 20 Dec 2026)

Everything below is final. Fix it if it breaks - never delete or hide it.

## Owner (ID 143) - Settings > OWNER (ONLY YOU)
- Hidden mode (hides only where he is; profile stays normal)
- My message over my mic (on/off)
- My tags (any tags, hide levels / VIP / SVIP / family)
- Edit profile and name font
- Owner Panel
- Salary requests
- Live dashboard
- Reports inbox
- Admin actions log (incl. his warnings)
- Announce to whole app
- Find any person or room
- Logged in with: join Gmail hness028 to ID 143 (guest login keeps the same account); Log out is stopped until the Gmail is joined

## Payments
- Play Store build (PLAY=1): Wallet packs are paid with Google Play (lib/playbill.dart + server /ban/iap); no WhatsApp / coin seller top-up there. The direct-link APK keeps WhatsApp and coin sellers.

## Owner on every card
- Owner tools: ID, gifts, emojis, voice, pictures, PM, room chat, DP ban (10 min ... 1 year, permanent, remove),
  official warning, reset name, remove picture
- Give VIP / SVIP, Send coins, Give badge / power, Ban ID + phone, Mic time of X
- Room supervisor / admin mark after the name = picture tag (purple hexagon star / green shield key), no written word
- Room supervisors can make / remove room admins; his own room holds up to 100 supervisors, other rooms 6
- Make / remove admin and supervisor (any room, any card), move mic, mic off with times, take off mic, kick

## Owner in every room (Menu)
- Owner lock, Edit room, Remove room picture, Reset room name, Pin room on Home
- Message on top of room, My message over my mic, Announce to whole app
- Chat freeze, Mute all mics, Clear all mics, Kick everyone out, Gold rain
- Mic lock options (10 min ... permanent, Owner lock), Lock all empty mics = owner lock
- Room-owner rights in every room, no password / fee / block

## Everyone
- My entries (Automatic VIP entry, Off, every owned entry, name strip on/off, hide others' entries)
- My mic time, Send salary (143 pinned first, then coin sellers), salary button on 143 / seller cards
- Share room, Share ID, Report, CP / Gifts / Honor on Me page
- 3D emoji tab (his 16 + ~150 Fluent 3D), Live tab
- Use / In use for every owned item

## Rules
- Nothing automatic on anyone's DP / profile / mic (no auto frame, ring or wave) - only what they put on.
  Only exception (owner 1 Jan): a new staff post puts its own frame on once. The person can take it off and put it on again (lib/postframe.dart), and it goes when the post goes.
- Typed chat shows only in the chat below (owner's own over-mic bubble only when his switch is ON).
- Rules are for users, never for ID 143.

## Added 20 Dec (locked too)
- Big CP card on Me page + full profile; worn nameplate on Me page + room card; family badge after VIP in the badge line (shiny name)
- Room picture tap = Room Info (settings, join fee, members); members pill = 1-2 pictures + count
- Emoji panel = 3D only (his 16 / Love / Faces / More) + Live
- 7 unique moving bubbles; 6 live-drawn entries (Comet, Wings, Portal, Thunder, Carpet, Galaxy)
- Floating Music button (drag anywhere); Chat tab rises over mics, see-through; room video 86% width
- 130+ 3D gifts (4 coins ... 1,000,000) each with its own show; Mega tab
- Gift count show (big 3D number, gift wall at 10+), lucky win multiplier + win bar, golden Lucky gifts with Lucky tag
- SVIP opens by playing (SVIP1 3.2M ... SVIP8 500M), VIP by buying; SVIP ladder, Hide SVIP badge switch
- Shiny level line on top of the gift panel; every progress bar shines (ShinyLevelBar)
- Chat badges: sending level bigger than receiving, family badge visible
- CP card = request: love card on everyone's screen, other person Accept / Reject anywhere in the app, card back on Reject; only ONE love (Couple) CP, other CP types unlimited
- Rocket box opened = rocket flight and rocket rain for everyone in the room; mic blinks while that person plays music; bubble corner medal per VIP/SVIP level
- Swipe a message = reply (room chat + PM, quoted); emoji panel stays open; emoji tabs Faces/New/Love/3D/More (Live tab removed on his order 23 Dec)
- Music: wave runs while playing (soft ring if none), music mode while music plays, call mode when only talking; no audio restart on screenshot / minimize / return
- Room video volume slider; Music button home low on the right, under the Rocket and the game remote
- Home > My: Follow (Rooms / Users) / Recently / Admin / Family, every followed and visited room shows. Users = the rooms my people are in right now, each a full room card with their small picture and name on it (one card per room), then the others as a plain list (1 Jan)

- Owner-only "User info" on every user card (ID 143): name, shown + inner ID, Gmail, IDs on same Gmail and same phone, city/area (only if the user allowed location once), country, gender, birthday, phone, app build, first login, last seen, Send email button. Data in uinfo/<uid> (lib/userinfo.dart).

## 23 Dec 2026
- Entering a room while on a call (Claude voice, WhatsApp, phone): the room's voice waits and never takes the mic; it connects by itself when the call ends, or at once when he unmutes on a seat (lib/rtc.dart _waitForCallEnd).
- Music: the song list is kept in two places (settings + files/music/list.json) and survives log out; "All phone songs" opens from the last search; big strip to drag + 10 s back / forward.
- Games added: Gem Slot, Original 777, Olympus, Mega Jackpot (three 3D reels), Bounty Champions, Fast Racers, Fruit Turntable, Lucky Gem. Same rounds, chances under "?", Games control and Beans as the other games.
- Live video: the screen stays on; leaving the app for a moment keeps the live (camera, mic, sound off; back when the app opens; ends after 3 minutes away). Lives carry a mark every 45 s ('hb'); a live with no mark for 4 minutes is not shown anywhere (lib/pk.dart liveFresh).
- Leaving a room always lets the mic go for the next room too (lib/rtc.dart leave).
- Every good app build also builds the Play file and sends it to Google Play internal testing by itself (secret PLAY_SA_JSON; .github/workflows/build-play.yml, ci/play_upload.py). Never production.
- Room bottom bar: chat, PM, emoji | gift box | menu, mic (the mic only while you sit on a seat); equal space between all of them; no solid bar: soft see-through round buttons with thin white icons, only the four dots in soft colours and the gift coloured (owner 1 Jan). On the right side above it, top to bottom (owner 31 Dec): Rocket, game remote (EVERY game: with friends on top, coin games under them; none in the 4-dot menu), round Music button. Music button = only the round record.
- Coin games: Minimize button (little round button brings the game back), one number per box (Greedy King keeps its own look), coins of everybody seen flying onto the board, small signs in the boxes.
- Games never stay stuck (31 Dec, lib/gamesafe.dart): coin games ask again when an answer of the server gets lost (5 s) and the lights keep running meanwhile; games with friends pass an idle turn and take out who is away twice in a row (chess: 3 minutes = the other one wins), a table everybody left is free again; Snake and Carrom sheets do not move under the finger.
- Room header: room name, Room ID, gift total and family name flow slowly in bright shiny colours with a white light crossing them. Menu > Header colours: 11 choices (kHeadCols, saved as 'headCol' on the room), for the owner and supervisors of every room; default Aurora.
- Ten more moving room backgrounds: Shooting Stars, Planets, Thunder Storm, Sky Lanterns, Butterflies, Autumn Leaves, Fireworks, Moon Sea, Party Lights, Diamond Rain.
- Emoji panel tab 'New' (second tab): his 24 3D people + moving Hairaan and Party.
- Emoji panel tab 'Fun' (third tab, 28 Dec): his 21 moving emojis, in place of the Love tab, which is gone on his order.
- Coin receipts: every coin order leaves a message to the person and to the owner (given / NOT given / arrived), chat "Coin receipts" (lib/receipts.dart).
- Official section (Messages top row + Me menu): complaints, my complaints with status, direct chat with every official; officials answer and mark solved (lib/official.dart).
- Chat pictures: long-press > Copy picture (PM + room), "Paste the copied picture" in the + menu, also goes to the phone's clipboard.
- PM: Sent / Seen under my own messages.
- Old Gmails without a number get their ID again; a login ended on the server is cleared by itself; the 20 Dec "log in again" happens only once.
- Noise cancel, FREE only (never Agora's paid AI filter): open mic goes low while nobody speaks into it; Normal / Strong / Off in the room Menu (Rtc.noiseSync).
- Salary: agents and hosts WEEKLY (Monday-Sunday, 4 hours on a mic in the week + a gift target); BD MONTHLY with a props pack once a month (Rewards > BD, lib/bdreward.dart).
- ID level 100 = 300 million.
- The owner's (ID 143) name is his alone: nobody else can take the name he has now, he can take any (lib/ownername.dart). His own name shows everywhere, also in the room profile.
- One name = one ID in the whole app (names/<key>, lib/ownername.dart): a name somebody has can not be taken again; changing or deleting frees it.
- The app's name for people is AFFI Voice Chat (kAppName, notification); under the icon on the phone just AFFI. Inside (package, servers, repo) it stays Second.
- Changing the mic: new seat taken and old one emptied in one step, only the newest tap counts (_seatGo); my only seat is never deleted by my own phone. A new wave / frame / name shows on the mic at once.
- Voice engine: GameStreaming (media sound) from the start, never Chatroom (that is call sound) and never switched in a room; muted on a mic = listener for Agora (Rtc._role), except while the muted mic is kept open (Rtc._warm, 31 Dec).
- Mehfil (23 Dec): gets every Second feature, own colours and layout: emoji tab New, all games behind its Games tile, floating Music button.
- Mehfil targets (23 Dec): agents and hosts are paid by the DAY (a day counts at 2 h on mic, config micDayMin; last 7 days listed), BD stays monthly; SVIP8 at 10 million coins (steps 100K, 300K, 750K, 1.5M, 3M, 5M, 7.5M, 10M). Second keeps its own.
- Mehfil's look (23 Dec): emerald + gold, NO pink anywhere (kVibeTurn, _sceneTurn, _app); own places: floating bottom bar Home/Chat/Games/Me, Games page with Friends first, room bar gift left - mic right. Game chips x10 like all its coins.
- 23 Dec night: moving (GIF) room picture for VIP6+ / SVIP; own room theme (photo for all, GIF VIP6+ / SVIP, rooms/<id>/bg/now); room supervisors may change the theme in every room.
- Coming back from the small bubble the mic is as it was left (muted stays muted).
- Custom gifts: ID level 20, 20,000 gold, one name = one gift, gift panel > Custom (lib/customgift.dart).
- Custom gifts (1 Jan): the maker edits (picture, name, price; free) or deletes the own gift: page behind the Custom Gift banner > My gifts, or the three dots on the gift in the gift panel; the app owner can do it with everybody's gifts.
- Room Info / Member panel: leather + gold (lib/royalpanel.dart). 80 more mic waves, 60 more bubbles. Emoji tab More is gone.
- Salary & target page for everyone (lib/salarypanel.dart): target, done, left, salary bills; the owner sees everybody and marks paid.
- VIP1-8 and SVIP1-8 frames (owner 28 Dec): SVIP 1-8 = new 3D gold frames after the owner's video: 1 blue crown, 2 crowned lion, 3 two dragons, 4 phoenix, 5 fire lion, 6 gold and red mask, 7 roaring lion, 8 crystal dragon that opens its mouth. VIP 1-8 = the frames that were on SVIP 1-8 before, with VIP on the plate. All 448 px, 32 pictures (assets/frame_pulse_svip1-8, frame_pulse_vipx1-8; made by tools/vipframes). They lie OVER the photo (lib/svga.dart kFrameOver); lib/me.dart kFrameHole says where the photo sits.
- Every VIP / SVIP level has its own moving name colours (lib/social.dart _kVipName / _kSvipName); Mehfil keeps its own.
- Wallet > Diamonds shows only what can really be exchanged (30%), 1 = 1 gold; never the full number.

- Moving pictures (GIF DP, room picture, themes, custom gifts) are shared as animated WebP (movingpic.dart), never as a small GIF.
- Coins, Beans and prices are short everywhere (1K, 1.25M) through fmt(); receipts also keep the exact number.
- Locking / unlocking mics never writes over a seat with a person on it (_emptySeat). A silent ID leaves the mic only after the server confirms it (_dropDead). The app owner's ID 143 sits down again by itself (_comeBack).
- Emojis have an "All mic" switch. The win card shows the winners' DPs (WinDp).
- Coin games take coins from the owner's ID 143 too (Me.spend game: true); everything else stays free for him.
- Games (not Mehfil), 28 Dec: a win is paid and shown in what it was played with: Coins win = full win in Coins plus 1 Bean for every 100 won, Beans win = full win in Beans (the win card and the top winners name it: winText). Always written in the game. Beans shop also sells VIP days. Beans never become coins, gifts or diamonds.
- Mic keeps its state: open stays open, muted stays muted when the app is minimized or somebody changes the mic.
- Light DPs (movdp.dart): only a small still picture travels; a moving one is stored once in mpic. Never send Me.thumb to the server, use Me.pic.
- "Shut Up" and 143 belong to the owner (words.dart): stars for everybody else, and the word "official" too (31 Dec). Public places also tell the owner ("Alerts" chat), all three words. Private messages are never sent to anybody; the person who got one can report it.
- Deleted room messages move to rooms/<id>/deleted: only the owner sees them. Chat search = tap a day.
- Cleared room chat never comes back (lib/chatrule.dart): who comes in or comes in again sees nothing old, back from Minimize = the chat of the own stay without the cleared part. Only the app owner (143) keeps seeing everything.
- Salary targets: gifts above a completed target (gifts + mic time) go on into the next week; a week without a completed target carries nothing.
- Salary targets are only for IDs with the Host / Super Host power.
- Posts (posts.dart, 25 Dec): nobody gives a power except the owner. People apply with the ID of the person above, staff only send requests, the owner approves. Every post also puts the ID on hosting (Host).
- A post brings the smaller posts and their centers (Host / Agency / BD / Manager center) by itself; each center shows the whole team with counts; the owner sees all teams (Teams: who has whom).
- Leave: a host asks to leave a team; the agency owner or the app owner lets him go at once (also without a request). The ID stays a host. Without an answer it happens by itself after 8 days; an agency can not refuse, only the app owner.
- Store > special IDs: SHUTUP (any spelling) and 143 are never sold; a special ID is looked up on the server and written in one step, so nobody can buy an ID somebody already has; only the looked-up ID can be bought, for its own price.
- Salary (Second): nobody sends diamonds for it. The app counts it (target + mic time), the owner sees one list 'Salary to pay' with accounts and marks paid.
- Receipts (lib/ledger.dart): coins, gifts, buying, games, rewards, diamonds, salary, posts, complaints, reports. Nobody has a delete button. Everybody sees the own ones, the owner all (Messages top row, Me menu), search by ID.
- Complaints and reports: one page with 2 tabs, a row on top of the owner's Messages with the open count, and a message to 143 for each one. They are marked solved / done, never deleted.
- Every week by itself: week over + target complete = the diamonds of that target go off the host's ID (no Mark paid needed), the surplus stays; diamonds that still count for a salary cannot be exchanged. Amounts in USDT + Rs.
- Me menu / Settings / Owner Panel: every entry stays where it is, take nothing out (owner 25 Dec, 9:05 pm: he wanted the full lists back).
- Owner: 'All staff' in the Me menu is the ONE place for posts, teams, requests, salary; every post that can give posts is its own group (resellers too), a person opens the team. Resellers have a Reseller center.
- Salary in USDT (lib/salarysend.dart): the week closes Sunday 12 at night, on Monday the host sees the salary and sends it to a reseller or the owner (never to a host); reseller marks 'I paid' (amount is counted again first), owner settles with the reseller in COINS (selling stock).
- Every kind of block has an Unblock: room Blacklist (room blocks, kicks, mic off, blocked only for me), All blocks with 4 tabs (rooms, banned IDs + phones, stopped in the app, only for me). Settings stays in the Me list.
- Coin games (Second): chips 500, 1K, 5K, 10K, 20K (Games control can switch to 500 - 100K).
- His 10 own pictures (gx_*: 6 cars, helicopter, tiger, macaw, paper plane) are entries, full-room shows (lib/gxshow.dart); as gifts they are no longer sold (doubles, 28 Dec). Second only.
- A gift / entry / worldwide banner shows only when it is played at that moment (Guard.justNow), never an old one again.
- Weak internet (26 Dec): a room opens at once with what the list knows, then lib/netfix.dart asks the ordinary web way and renews the line; never "?". Chat lines carry a very small picture; 25 old lines; the room list rests while a room is open.
- Kick goes only down (see 28 Dec); the button is on every card (mic, chat, members), but only for people below me.
- Light app (26 Dec): endless movements (names, badges, frames, room backgrounds) use LightLoop (lib/lightloop.dart, one shared clock, 24 a second, still when not on the screen), never AnimationController..repeat(). Pictures are opened only as big as they show. An ID without name / picture shows a person sign, never "?". The room list also comes the ordinary web way when the Firebase line hangs.
- Edit profile (26 Dec): button under my name on Me, in the Me list, in Settings, on my own profile and on my own card in a room. Saving never hangs on a weak net; a name that is not free does not stop the rest from being saved.

## 28 Dec 2026
- Posts: everybody with a post sees and gives only the posts BELOW his own (powers.dart postsBelow), in Apply for a post and My Team.
- One rule in every room (liveroom.dart _above): nobody kicks, takes off the mic or turns off the mic of the same or a higher post; the buttons do not show. Supervisors never kick each other, but may change each other's mic. Supervisors open kicks in every room (Menu > Kicked out). Nobody kicks or moves 143.
- Gifts play under the mics; lucky gifts and quick taps are a stream to every chosen mic, with sender lines and the win plate, the same as AFFI Ludo (luckystream.dart).
- Coin games: a win pays the full number on the box, in coins. How much comes back is set for all games at once in Games control ("Coins that come back").
- Light app: big moving pictures are not in the APK, each comes the first time it is looked at and stays on the phone (pack.dart, ci/pack.py, releases second-pack-1, 2, 3 ...). Never delete or change any of them: every build reads the older ones too. Until a name plate, family shield or moving emoji has arrived, its first picture stands there (PackPic).
- IDs in a room are hidden only after two missed marks, never because my own line hangs.
- Bounty Football, Speed Racing and Luxury Car look like the owner's three screenshots (stadium; dark hall with a red board; purple hall with the record on the left), small badges, our own signs only: no real club or car logos.
- Gifts (second build of 28 Dec): Lucky tab = only the owner's 13 golden videos (lk_feather ... lk_sack). The older lucky gifts, gifts that are only a still picture, and doubles are no longer sold (kGoneGifts in ui.dart); their names, pictures and shows stay for old messages. No green behind any gift.
- Exclusive goes up in steps of 1 lakh (100,000 Silver Vintage Car ... 500,000 Golden Rocket, 600,000 Fire Tiger, 700,000 Lion, 800,000 Helicopter, 900,000 Crown Black Luxury, 1,000,000 Roaring Lion; the owner's own prices for the jets: 400,000 Golden Fighter Jet, 600,000 Royal Fighter Jet); the dearer, the bigger the show; in the list the cheapest first, the big lion last (gifts100.dart, swirlshow.dart).
- Our own 11 whole-screen gift films (29 Dec), cheap on purpose, 5,000 to 50,000: Couple tab Red Kiss 5,000, Do Dil Ek Teer 10,000, Heart Balloon 15,000, Love Lock and Love Swans 20,000, Diamond Ring 25,000 (all six say "Love You"); Luxury tab Treasure Chest 30,000, Royal Crown 35,000, Royal Ship 40,000, Dream Castle 45,000, Fire Phoenix 50,000. Each with its own sound; none of them is a worldwide film.
- Worldwide gifts (kWorldGifts): Roaring Lion, Crown Black Luxury, Helicopter, Lion, Golden Rocket, Golden Fighter Jet and Royal Fighter Jet (exactly these seven) play over the whole screen of everybody who has the app open, in every room and outside, one after the other, each with its own sound (worldgift.dart _wholeScreen); a small gold "Worldwide" tag stands on them in the gift list.
- Every gift has a sound of its own, no two gifts in the list share one (ci/films_test.dart checks it); real lion roars timed to the open mouth, every car its own engine and horn, the Roaring Lion the heaviest (giftsound.dart, assets/snd, tools/giftsounds; CC0 recordings and MIT instruments): only on the own phone, softer than the voices, off with Menu > Sound or Menu > Animation, silent during a phone call.
- Battery: mics are drawn again only when somebody starts or stops talking; endless movements go to 14 a second after 25 s without a touch; app checks rest while the app is behind other apps. Keep the seat marks as they are.
- Mic seats (Store > Seat Frame, Menu > Seat style): clean edges, all the same size. 12 new mixed designs; the four with a mic drawn on them (Royal, Ruby, Emerald, Violet Throne) are out for good, whoever had one gets the seat of the same colour (kSeatGone).
- Lucky stream (1 Jan, the same size, motion and speed as the owner's video 6099, for all lucky and small gifts): the gifts come out of the mic of the person who plays them, one behind the other (x7 = seven, 0.13 s apart), grow on the way to the middle under the mics and gather there big in golden glitter; from there row after row goes on, one gift to every chosen mic in a straight line, quickly smaller (never dots of light). Sender without a mic: they grow in the middle. Never big over the mics. The win plate (GOT ... gold) is small, never at the top.
- Gift panel like the owner's two pictures (28 Dec): no cards, bright gold-lit pictures filling their place (assets/still_g_*.webp, one for every gift sold; a new gift needs one too), name and coin price below.
- Private chat: a card on top with photo, badges, ID and Track; a tap opens the profile, the arrows fold it (track.dart). Track opens the voice room the person is in now; codes, fees, kicks and Hidden mode count.
- Golden Home (homelook.dart, art from tools/make_home_look.py, our own): golden header with My / Popular / New / Video, framed banner, Charm / CP / Family cards with the real TOP 1, 2, 3 (owner 1 Jan: in Charm and Family everybody stays on the own place, TOP 1 in the middle, 2 left, 3 right, and a place changes only when somebody gets more points; only the CP card turns, TOP 1, 2, 3, each couple under its own number; boards come from the server, not from the phone's old copy: boardNow), country chips with an arrow, cream room cards with golden frames, at the bottom the "Yaqoot" bar picked by the owner on 1 Jan 2027 (HomeBar: pearl white with a hair-thin silver edge, the open page in a long ruby button with its name beside the icon, ruby 3D icons for the others, red number of unread messages; no thick rim, no gem in the middle, no fireworks, no water bubbles), Charm (purple star), CP (ruby heart) and Family (blue crown) cards with Top1, Top2, Top3 in ornate frames, gold / silver / bronze crest on the first three rooms of Popular, a small crown by the room level. Everything of the old Home stays: pinned rooms, notice, room level bar, pictures of who sits in the room, owner's three dots, Live; Go live is a button on top of the Live page. New Year look (newyear.dart, pearl white with silver, picked by the owner 31 Dec): fireworks and lanterns on top of every main page, "Hello 2027" slide before the Custom Gift banner; ends by itself on 15 January 2027 or with the switch in Owner center > App control. New art: tools/newyear. Mehfil's Home is not changed. A tap on Charm, CP or Family opens the whole list with places, IDs (Family: the ID of its maker) and points, with Wealth beside them (toplist.dart); a tap on the Custom Gift banner opens "Make my own gift".
- Falling balloons on Home (homefall.dart, owner 1 Jan 2027): when the app opens, 18 small gold-and-red balloons, gold stars and party poppers fall from top to bottom over Home, once and slowly (about 4 seconds each, 5.5 in all; 2 in all was too fast for the owner), then nothing is left; also when somebody comes back after more than 5 minutes. They never catch a tap. Our own 3D art (tools/homefall/art.py). Mehfil does not have it. Test: ci/homefall_test.dart.
- People's posts (feed.dart): Home > Video. Follow / Hot / New, golden + for a new post: thoughts, up to 3 pictures, or the CP card (Love: the owner's design of 28 Dec, moving while it is on the screen: arrow heart, ruby heart, heartbeat line, both pictures at its ends, names). Like, comment, share to friends (PM with 'Open post'), bell for likes and comments. Three dots: report, hide, block; own posts can be deleted, 143 can delete every post and comment. Pictures are checked like chat pictures; owner tools can stop a person's posts.
- Store > Frame > New moving frames (owner 2 Jan, storeframes.dart): frames cut out of the owner's videos, rented with coins for 7, 15 or 30 days, in the Bag while rented, off with the last day; tied to no VIP level and no post. They move only while on the screen. SVIP and VIP keep their own frames. Store > Room Frame: three come with VIP4, VIP6, VIP8, the numbered ones belong to the top 3 rooms; none is sold. Test: ci/storeframes_test.dart.
- CP designs of the owner (28 Dec, assets/cpseat_*.webp, tools/make_cp_seats.py): in a room they move only while the two CP partners sit on mics side by side in the same row (cpfx.dart cpBetween), on top of the edge between the two mics, and stop when one leaves. Love = crystal hearts with an arrow, heartbeat line and butterflies (1 Jan, cpseat_crystal, tools/cp_crystal, drawn by us after his video); the neon heart with the hugging couple from his two videos (cpseat_couple, tools/make_cp_couple.py) is the Couple Heart, bought on its own for 50,000 coins on the CP page or in Store > Cards (cpcouple.dart), once for good, can be taken off and put on, and one partner having it on is enough for both to see it; Brother = green handshake with beating wings, green stars growing behind it and a waving flag with the CP level (1 Jan, after his recording, cpseat_brothers, tools/cp_brothers); Best Friend = handshake badge; Sister / Relative = pink winged heart; Cousin = ruby heart. The CP card on every profile shows the same design of that CP. No green screen behind any of them. The CP page and the CP cards in Store show each CP with its real moving design on two mics, and a tap shows it big, before anybody takes one (owner 1 Jan, cpfx.dart CpDemo).
- Big gifts play over the whole screen like the Roaring Lion (big, edge to edge, whole to the end). Every small gift, Couple too, goes to the people like a lucky gift. No gift breaks into small scattered pieces. The strip with the names (sender, to whom, how many) is one small line right of the All / Chat / Gifts tabs (owner 1 Jan), never over a seat, a message, the gift box or the buttons.
- A played gift is on the screen at once (owner 1 Jan): a gift being played or picked is fetched before every other picture (pack.dart rush); while its film is not on the phone its own picture plays (swirlshow.dart), the film takes over when it comes within 8 s and never starts later. On Wi-Fi all gift films come ahead by themselves (lib/giftfilms.dart). The gift message is written before the counters. Test: ci/giftnow_test.dart.
- The phone's mic belongs to the app ONLY on a mic seat (owner 29 Dec; lib/rtc.dart _hold): on the seat with the mic open it stays, room open or minimized; off the seat (left, taken off, also while minimized; a song playing) it is let go at once, and entering a room never opens it.
- Another app records (a WhatsApp voice message): the mic is lent to it at once, also on a seat; seat, mute state and room sound stay, and the mic comes back by itself (Rtc._lend / _takeBack, 'rec' in MainActivity). A call (phone, WhatsApp, Claude voice) still silences the room until it ends. Android 9 and older can not report another app that waits for the mic.

## 29 Dec 2026
- Firebase daily limit (lib/saver.dart): gift combos are added up for 3 s (first tap at once), one board write for all receivers, mic time goes up 5 minutes at a time (kept on the phone), "still here" marks are never queued on top of each other. Do not go back to one write for each tap / minute.
- Search finds a person also without a saved public card (ids -> users). A private message and its chat card are saved in ONE step; a message that has not left the phone says "Not sent yet".
- Mic seats are safe (owner 29 Dec, lib/seatsafe.dart): sitting down, moving and leaving are done on the server in one step, never as a write that waits on the phone (after a day over the Firebase limit such old writes put old IDs over people sitting there). A room and the Home cards show people only after the server has answered, never the phone's old copy. A mic that cannot be taken says why.
- Room sound never stops by itself (owner 31 Dec, lib/rtc.dart): mute stops only my own voice, the phone's mic is not opened or closed for it while the room is on the screen (that interrupts the others' sound); it is let go when the app is left, another app records, a call comes, off the seat, with Bluetooth earbuds and on Android 9 and older. A call counts only after two looks a second apart (our own closing mic was taken for a call). One join at a time, an old page never cuts the new room, a voice line that broke connects again by itself.
- Back from Minimize the ID stays on its mic (_bubbleSeat); whoever was taken off only because his phone was silent sits down again on it. While the server saves no marks (Beat.works) nobody is taken off a mic or out of the members list for being silent.

## 31 Dec 2026
- Treasure Rocket (owner 31 Dec, lib/rocketbox.dart): four AFFI rockets of our own, each bigger than the one before: blue, red, purple, golden king with a crown (tools/boxrockets; films boxrkt1-4 in the pack, small moving pictures room_rkt1-4 in the app). Opening a box lets ITS rocket fly over the whole screen with its own sound, for the opener (Skip) and for everyone in the room, then the box opens. Every box holds at least 8 different things (VIP / SVIP frame, frame, coloured name, ride, mic seat, badge, nameplate, mic wave); the opener gets 3 of them by luck, everybody else in the room one, or coins. The Rocket tile in the room always shows the last one, the golden king. Won VIP / SVIP frames stand in the Bag and go off when their days are over.
- Levels never go down by themselves (31 Dec, lib/lvkeep.dart, test ci/level_test.dart): sending, receiving, family, room level and the SVIP / VIP that come from them only grow. An older copy of the account or of a room never pulls one down; VIP / SVIP given for some days still end. Coins and diamonds are not touched by this.
- Room chat (owner 31 Dec): badges of every message, picture messages too, go on in a second line inside the bubble; messages start under the All / Chat / Gifts tabs, never behind them; no pale box around level badges (fx_sparkle / fx_embers hold only sparks, the light is cut to the badge: GleamPic).
- Posts without a picture of the owner wear our own 3D badges (31 Dec, tools/rolebadges, assets/roleb_*): each its own lovely colour and sign, not everything gold. The dark plates of the sending level have a coloured glass, one colour per 10 levels.
- Room banners (lib/winstrip.dart, 1 Jan): a game win comes on the red dragon with that game's own logo on top, name, Got and the coins (or beans); a gift comes on the flowers with sender, receiver, gift and count. Small, only between the trophy and the members count: never over the room name, the trophy or the mics. Wins of the coin games are told to the room through rooms/<id>/game/wheel, only after the lights have stopped. The newest 3 wait, nothing older than 10 s is shown.
- Coin games (owner 31 Dec): a win is saved at once but comes into sight only when the wheel has stopped and the win card is up: wallet, Beans, 'Won today', ranking and the room's dragon banner (Held in lib/state.dart; screens show Me.goldNow / Me.beansNow, never Me.gold / Me.beans; test ci/heldwin_test.dart). Closing the game while the wheel turns neither loses the win nor shows it early.
- Reseller PIN (owner 1 Jan 2027, lib/pinbox.dart): own Save PIN button, a green line only when the server confirmed the PIN, a red line with the reason when not, and 'PIN is set / no PIN yet' for the ID; the owner can look at any reseller's PIN behind the eye button and change it there; nobody else sees a PIN. In Resellers, VIP resellers (Control) and for a super reseller's own resellers.
- Resellers page (owner 1 Jan 2027, lib/resellers.dart): one card per reseller with ID, position (Super Reseller, Reseller, Reseller under ...), name and the PIN behind the eye; a tap on the ID opens everything of that one reseller in one place: stock / sent / given, PIN, give or take stock, freeze, super, VIP stock, its own sends, what it got. The mixed lists of everybody, also gold to IDs that are no resellers, are under 'All records' with a search.
- Messages > Official (owner 1 Jan, lib/notes.dart + lib/officialhub.dart): ONE line "Official" on top of Messages; inside it a section for every kind of message: Complaints and reports, Receipts of everyone (owner), Coin receipts, Salary, Posts and team, Alerts (owner), each with its own unread count, who it is from and a button to that person's chat. A message the app writes by itself goes through sendNote, never into the chat of two people. Older ones are not moved or deleted: they are shown in their section, and a chat with nothing else in it is not in the list.
- Families (owner 1 Jan): only the owner can change a family name, remove its picture or the whole family (Owner Panel > Families, the card of a person, Top list > Family). It reaches every phone through the app settings (famCut); coins, diamonds and levels of the members stay. lib/famcontrol.dart, ci/famcontrol_test.dart
- Applying (owner 1 Jan): every post and every leave from a team needs the owner's yes, nobody else's; the message in Official > Posts and team says who asked, for whom, under whom, with Approve / Refuse in it (requestbar.dart). A family's own maker takes people in (famjoin.dart: profile > Apply to join); the owner only sees it in Official > Families. CP cards and salaries sent to a seller are shown to him without an alert. Room owners pick supervisors (6), supervisors pick admins, without asking anybody.
- Owner control (owner 1 Jan: "I can see, edit and remove anything; users keep doing their small things"): on a person Owner tools > Change their name / End a CP; on a live End this live, long press on a comment deletes it; on a post Edit the text; Room powers & blocks > Remove for any supervisor or admin. Everything asks once and is in the admin actions log. Private messages are only read after a report, never changed.
- "LUCKY GIFT - GOT" plate (1 Jan, lib/luckystream.dart): on the left under the tabs, slim, its green see-through so the messages behind it can be read. With the keyboard open nothing of the lucky gifts stands on the typing line or the send button: the running numbers (names, x7, combo) and the plate move to the left above the line. Owner 2 Jan: BOOST is always on the right, for the thumb: low above the bar, with the keyboard open right above the Send button, never on it. In the flower banner the whole name of the gift can be read; how many stands on the gift's picture.
- Coin games (1 Jan): a round without a winning sign shows as X0 in the game's colours (NoWinSign), never as a crossed circle, and the card says how much I played. How many rounds have no winning sign is only the owner's setting (Games control > Winning rounds). A lost round is still known as played when the game is minimized and opened again (test ci/nowin_test.dart).
- Muted by the app owner = no room sound either (owner 1 Jan, lib/rtc.dart setDeaf, lib/liveroom.dart deafUntil): when the owner turns somebody's mic off in a room (Mic off, pick how long), that person hears nothing of that room: no voices, no songs, no room video, no gift sounds. Leaving and coming back, the Sound button, minimizing and the end of a phone call do not bring it back; 'Turn mic back on' or the end of the time does. A mute by a room owner, supervisor or admin, and 'Mute all mics', close only the mic. Needs this version on the muted person's phone. ci/mic_test.dart
- Sound and Animation (owner 1 Jan 2027, lib/roomfx.dart, ci/roomfx_test.dart): room Menu > Sound and Animation. 'Only for me' (everybody, kept on the own account): room sound, gift sounds, every banner and every animation on or off; 'Whole room' (room owner, supervisors, app owner; rooms/<id>.fx) the same for everybody in the room, and no animation for gifts under 200,000 / 100,000 / 20,000. A thing plays only when both say yes. Everything is on until somebody switches it off. The room sound itself is not kept: it is on again in the next room. Messages of the app owner (top of the room, announcements) have no switch. New banners, sounds and animations of a room ask RoomFx.on(...) first.
- Profile card of every level (owner 1 Jan, after his video 6098.mp4, lib/procard.dart, art from tools/profilecards, our own): VIP1-8 and SVIP1-8 each open their own moving card by themselves (wings and colours of that level, fire, lightning from VIP7, falling gold, more with every level; ID 143 has the SVIP8 card); people without VIP keep the app's own card. Short and wide like his video (2 Jan): low, broad wings behind the picture, nothing stands up like a sword or a tower, the picture in a plain white ring without a frame. On every card a line of everybody the person has a CP with, picture and CP level, Love first; a tap opens that person's card. Every button of the card stays. Every SVIP can put an own video or GIF on the card (Edit profile > My card video, or the button on the own card; first 6 seconds, no sound, checked like every picture); the owner takes anybody's off on their card or in Owner tools.
