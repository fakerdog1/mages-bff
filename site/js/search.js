/* A small in-page index. Normalize once and score each distinct word once per query. */
(function () {
  "use strict";
  function fold(text) {
    return text.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "")
      .replace(/œ/g, "oe").replace(/[^a-z0-9]+/g, " ").trim();
  }

  // Bounded edit distance, including adjacent transpositions (e.g. "poratl").
  function close(a, b, limit) {
    if (Math.abs(a.length - b.length) > limit) return false;
    let before, prev = Array.from({length: b.length + 1}, (_, i) => i);
    for (let i = 1; i <= a.length; i++) {
      const row = [i];
      let best = i;
      for (let j = 1; j <= b.length; j++) {
        let n = Math.min(row[j - 1] + 1, prev[j] + 1, prev[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
        if (i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1]) n = Math.min(n, before[j - 2] + 1);
        row.push(n);
        best = Math.min(best, n);
      }
      if (best > limit) return false;
      before = prev;
      prev = row;
    }
    return true;
  }

  const groups = [
    "ads ad advert adverts advertising advertise annonces pub publicite", "invite invites invitation invitations inv inviter",
    "auto automatic automation automatically automatique automatiquement automatisation",
    "replies reply responses answers reponses repondre", "cart panier", "mats materials reagents composants compos",
    "money gold earnings income revenue profits gains revenus", "portal portals port tp portail portails",
    "customers customer clients client buyers acheteurs", "community communities communaute communautes",
    "settings options preferences reglages", "sound sounds audio alert son sons", "whisper whispers chuchoter chuchotement",
    "ench enchant enchanting enchants enchantements enchantement", "price prices pricing fee fees prix tarif tarifs",
    "agi agy agility agilite", "int intel intellect intelligence", "stam stamina endu endurance", "str strength force",
    "dmg damage degats", "bracer bracers wrist wrists brassards", "boots feet bottes", "cloak cape clok",
    "chest plastron", "weapon arme", "neck necklace collier", "speed vitesse", "water eau", "food bread nourriture"
  ].map(s => s.split(" "));
  const skip = new Set("how do i can to my a an the is for of and in on le la les l de des du d et un une pour mon mes je comment".split(" "));

  window.bffSearch = function (entries) {
    const index = entries.map(({item, fields}) => ({
      item, fields: fields.map(([text, weight]) => {
        const value = fold(text);
        return {value, weight, words: value ? [...new Set(value.split(" "))] : []};
      })
    }));
    return function search(raw) {
      const phrase = fold(raw);
      if (!phrase) return [];
      let words = [...new Set(phrase.split(" "))];
      const terms = words.filter(w => !skip.has(w));
      if (terms.length) words = terms;
      const scores = words.map(word => {
        const cache = new Map(), aliases = groups.find(g => g.includes(word));
        const limit = word.length >= 8 ? 2 : 1;
        return function score(w) {
          if (!cache.has(w)) {
            let n = 0;
            if (w === word) n = 10;
            else if (word.length >= 2 && w.startsWith(word) && !/^\d+$/.test(word)) n = 8;
            else if (aliases && aliases.includes(w)) n = 7;
            else if (word.length >= 4 && w.includes(word)) n = 6;
            else if (word.length >= 4 && word.length <= 28 && close(word, w, limit)) n = 5;
            cache.set(w, n);
          }
          return cache.get(w);
        };
      });
      const results = [];
      for (const {item, fields} of index) {
        let phraseBonus = 0;
        const best = scores.map(() => 0);
        fields.forEach(({value, weight, words}) => {
          scores.forEach((score, j) => {
            let n = 0;
            for (const w of words) {
              n = Math.max(n, score(w));
              if (n === 10) break;
            }
            best[j] = Math.max(best[j], n * weight);
          });
          const bonus = value === phrase ? 24 : (" " + value + " ").includes(" " + phrase + " ") ? 9 : 0;
          phraseBonus = Math.max(phraseBonus, bonus * weight);
        });
        if (best.includes(0)) continue;
        results.push({item, score: best.reduce((a, b) => a + b, phraseBonus)});
      }
      return results.sort((a, b) => b.score - a.score);
    };
  };
})();
