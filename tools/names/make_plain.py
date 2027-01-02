"""Makes lib/plainletters.dart: which plain letter or digit every styled or look-alike sign stands for."""
import unicodedata as u

HAND = {  # look-alikes of the usual "fancy font" generators that Unicode itself does not join
 'a': 'αаᴀɑɐ₳ᗩᎪᏗɅΛ卂ﾑልꍏдДΔӐ∀', 'b': 'βвʙ฿ᗷᏰ乃ьЬɓɃƀБ๒ꌃ', 'c': 'сᴄ¢₵ᑕፈ匚ƈȼȻ©ርꉓ', 'd': 'ᴅ∂đɖɗÐᗪᎴꁕ', 'e': 'еєᴇε£ɛɇɆΣᗴᏋ乇єЄəꍟ',
 'f': 'ƒғꜰ₣ᖴᎦ千ʄꎇ', 'g': 'ɢɠǥ₲ǤᏀᎶgɡɢꁅ', 'h': 'нʜηɧɦħĦⱧһҺЊΉᕼᏂᏲ卄んђዘНΗꃅӇ', 'i': 'ιіɪıįɨłᎥ工丨ɩ!İІΙᶤꀤ', 'j': 'јᴊʝɉᒍᏠフנꀭ', 'k': 'кᴋκƙ₭ᏦҜꀘ',
 'l': 'ʟℓłⱠ₤ŁɭℒᒪᏝㄥʅɬ꒒ӏ', 'm': 'мᴍɱ₥ᗰᎷ爪๓ꂵ', 'n': 'иɴηп₦ŋɲᑎᏁ几ภꈤ', 'o': 'οоᴏσөØøɵ๏ᗝᎧㄖ口օ◯○⭕ꂦФфΘθ', 'p': 'ρрᴘþ₱ƤƥⱣᑭᑬᎮ卩ק℗քРΡ℘ꉣ', 'q': 'ǫզᑫᎤ۹',
 'r': 'яʀгɾ尺ɽⱤᖇᏒɌɍꋪ', 's': 'ѕꜱᔕᏕ丂ʂ₴รꌗֆЅՏՏႽ§ꙅƨƧ꒚', 't': 'тᴛτ†ƭŧŦ₮ፕᎿᏖㄒ七ɬȶТΤꓔƬ꓄ʈ┬', 'u': 'υᴜцʊմսᑌᏬㄩυยʉɄЦՄɥᑘᙀꀎꓴ∪ᘮч', 'v': 'νᴠѵ∨√ᐯᏉṿꓦ', 'w': 'ωᴡшщ₩ᗯᏇ山ฬꅏ',
 'x': 'хχ×Ӿ᙭乂ꊼ', 'y': 'уʏγ¥ɏɎყᎩㄚקꌩ', 'z': 'ᴢʐƶƵ乙ᏃꁴΖ',
}
FIRST = {'ɥ': 'h', 'ɬ': 't', 'η': 'h', 'ק': 'p', 'ł': 'l'}  # one sign, two readings: what it is in the owner's words
out = {}
for c in range(0xA0, 0xFFFF):
    s = chr(c)
    d = ''.join(x for x in u.normalize('NFKD', s) if not u.combining(x))
    if len(d) == 1 and d.isascii() and d.isalnum() and s != d: out[s] = d.lower()
    elif 0x249C <= c <= 0x24B5: out[s] = chr(c - 0x249C + 97)      # (a) in one sign
    elif 0x2776 <= c <= 0x277E: out[s] = str(c - 0x2775)          # digits in black circles
    elif 0x2780 <= c <= 0x2788 or 0x278A <= c <= 0x2792: out[s] = str((c - 0x2780) % 10 + 1)
for l, t in HAND.items():
    for s in t:
        if not s.isascii(): out[s] = l
out.update(FIRST)
by = {}
for s, l in out.items(): by.setdefault(l, []).append(s)
with open('lib/plainletters.dart', 'w') as f:
    f.write('''// Made by tools/names/make_plain.py. "Fancy fonts" are other signs, not other fonts: every sign here stands for the plain
// letter or digit in front of it, so that a name is the same name however it is written (owner 2 Jan, lib/words.dart).
const kPlainLetters = <String, String>{
''')
    for l in sorted(by): f.write("  '%s': '%s',\n" % (l, ''.join(sorted(by[l]))))
    f.write('};\n')
