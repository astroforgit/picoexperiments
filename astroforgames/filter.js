const search = document.querySelector("#search");
const platform = document.querySelector("#platform");
const cards = [...document.querySelectorAll(".card")];
const normalize = value => value.normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/ł/gi, "l").toLowerCase();
const plural = new Intl.PluralRules(document.documentElement.lang);
function gameCount(n) {
  const forms = document.documentElement.lang === "pl"
    ? {one: "gra", few: "gry", many: "gier", other: "gier"}
    : {one: "game", other: "games"};
  return n + " " + forms[plural.select(n)];
}
function filterGames() {
  const term = normalize(search.value.trim());
  const machine = platform.value.toLowerCase();
  let visible = 0;
  for (const card of cards) {
    card.hidden = !normalize(card.dataset.title).includes(term) || !card.dataset.type.toLowerCase().includes(machine);
    if (!card.hidden) visible++;
  }
  document.querySelector("#count").textContent = gameCount(visible);
  document.querySelector("#empty").hidden = visible !== 0;
}
search.addEventListener("input", filterGames);
platform.addEventListener("change", filterGames);
document.querySelector("#clear").addEventListener("click", () => {
  search.value = platform.value = "";
  filterGames();
  search.focus();
});
document.querySelector("#tools").hidden = false;
filterGames();
