// Owner 2 Jan: his name written in another "font" got through and he was not told. Every style counts as the plain letters now.
import 'package:flutter_test/flutter_test.dart';
import 'package:second/words.dart';

void main() {
  const fancy = [
    'Shut Up', 'SHUTUP', 'sh.ut up', r'$hut up', '5hut up', 'शट अप', 'شٹ اپ', // as before
    '𝐒𝐡𝐮𝐭 𝐔𝐩', '𝑆ℎ𝑢𝑡 𝑈𝑝', '𝓢𝓱𝓾𝓽 𝓤𝓹', '𝒮𝒽𝓊𝓉 𝒰𝓅', '𝕾𝖍𝖚𝖙 𝖀𝖕', '𝔖𝔥𝔲𝔱 𝔘𝔭', '𝕊𝕙𝕦𝕥 𝕌𝕡', '𝚂𝚑𝚞𝚝 𝚄𝚙', '𝗦𝗵𝘂𝘁 𝗨𝗽', '𝘚𝘩𝘶𝘵 𝘜𝘱',
    'Ⓢⓗⓤⓣ Ⓤⓟ', '🅢🅗🅤🅣 🅤🅟', '🅂🄷🅄🅃 🅄🄿', '🆂🅷🆄🆃 🆄🅿️', '⒮⒣⒰⒯ ⒰⒫', 'Ｓｈｕｔ Ｕｐ', 'ꜱʜᴜᴛ ᴜᴘ', 'ˢʰᵘᵗ ᵘᵖ', '🇸 🇭 🇺 🇹  🇺 🇵', 'shut 🆙',
    'ѕнυт υρ', 'Ѕһut Uр', 'ᔕᕼᑌT ᑌᑭ', '丂卄ㄩㄒ ㄩ卩', '₴ⱧɄ₮ ɄⱣ', 'ֆɦʊȶ ʊք', 'รђยt ยק', 'ŞĦỮŦ ỮƤ', 'ᏕᏂᏬᏖ ᏬᎮ', 'Šĥùţ Ûṗ', 'ʂɧųɬ ų℘',
    'S̶h̶u̶t̶ U̶p̶', 's͓̽h͓̽u͓̽t͓̽ u͓̽p͓̽', 's\u200bh\u200bu\u200bt\u3164up', 'ꜱ•ʜ•ᴜ•ᴛ•ᴜ•ᴘ', 'dn ʇnɥs', 'dՈ ʇnɥS',
    '143', '𝟏𝟒𝟑', '①④③', '1️⃣4️⃣3️⃣', '¹⁴³', '１４３', '❶❹❸', '१४३', // his ID
  ];
  const fine = [
    'Shoaib', 'Shahid up', 'she put up with it', 'shut the door', 'what is up', 'Ayesha 💕 Khan', 'Привет, как дела? Шутка', 'Καλημέρα σε όλους, τι κάνεις', 'आप कैसे हो, शाम को आना', 'آپ کیسے ہیں، شام کو آنا',
    '你好，今天七点见', 'สวัสดีครับ วันนี้สบายดีไหม', '안녕하세요 반가워요', '𝓐𝔂𝓮𝓼𝓱𝓪', '𝐊𝐢𝐧𝐠', 'ꜱʜᴀʜɪᴅ', 'Ştefan Ünal Çelik', '🇵🇰🇮🇳🇺🇸🇹🇷', '1430 coins', '𝟏𝟒𝟑𝟎', '5143', '1.43', '143,000', '143k', '①②③④', 'office le jao', '©2027 £50 ¥100 ₹143.5',
  ];
  test('his name and ID in every style: stars, and he is told', () {
    for (final t in fancy) {
      expect(Words.hasMine(t), true, reason: t);
      final s = Words.stars('Hi 😀 $t, 𝓬𝓸𝓶𝓮');
      expect(s.startsWith('Hi 😀 ***'), true, reason: '$t -> $s');
      expect(s.endsWith(', 𝓬𝓸𝓶𝓮'), true, reason: '$t -> $s'); // the rest stays as it was written
      expect(Words.hasMine(s), false, reason: s);
    }
  });

  test('ordinary names, words and numbers of many languages stay', () {
    for (final t in fine) {
      expect(Words.hasMine(t), false, reason: t);
      expect(Words.stars(t), t);
    }
  });

  test('the word official in another font too', () {
    for (final t in ['official', '𝐎𝐟𝐟𝐢𝐜𝐢𝐚𝐥', 'ᴏꜰꜰɪᴄɪᴀʟ', 'Ⓞⓕⓕⓘⓒⓘⓐⓛ', 'оffісіаl']) {
      expect(Words.hasOfficial(t), true, reason: t);
      expect(Words.stars(t), contains('***'), reason: t);
    }
    expect(Words.hasOfficial('off, I call'), false);
  });

  test('the short form Shut: alone or as a word of its own, never the English verb', () {
    for (final t in ['Shut', 'SHUT', 'shut 😂😂', 'S.H.U.T', r'$hut', 'Sut', 'SUT', '𝓢𝓱𝓾𝓽', 'ꜱʜᴜᴛ', 'Ⓢⓤⓣ', 'शट', 'Shut bhai kahan hai', 'salam Shut', 'King 𝐒𝐡𝐮𝐭 aa gaya', 'Shut7']) {
      expect(Words.hasMine(t), true, reason: t);
      expect(Words.stars(t), contains('***'), reason: t);
      expect(Words.hasMine(Words.stars(t)), false, reason: Words.stars(t));
    }
    for (final t in ['shut the door', 'please shut the window', 'the shop is shut', 'shutter', 'shutdown', 'shut down', 'sut de yaar', 'Sutlej', '@Shut salam', 'shot', 'suit', 'shuttle', 'Shutesh', 'keep your mouth shut', 'we shut it at 9']) {
      expect(Words.hasMine(t), false, reason: t);
      expect(Words.stars(t), t);
    }
    expect(Words.stars('King 𝐒𝐡𝐮𝐭 aa gaya'), 'King **** aa gaya');
  });

  test('a mention of him stays', () => expect(Words.stars('@Shut Up salam'), '@Shut Up salam'));
}
