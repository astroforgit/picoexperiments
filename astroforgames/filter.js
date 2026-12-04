const search = document.querySelector("#search");
const platform = document.querySelector("#platform");
const cards = [...document.querySelectorAll(".card")];
const normalize = value => value.normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/ł/gi, "l").toLowerCase();
function filterGames() {
  const term = normalize(search.value.trim());
  const machine = platform.value.toLowerCase();
  let visible = 0;
  for (const card of cards) {
    card.hidden = !normalize(card.dataset.title).includes(term) || !card.dataset.type.toLowerCase().includes(machine);
    if (!card.hidden) visible++;
  }
  document.querySelector("#count").textContent = visible + (visible === 1 ? " game" : " games");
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
