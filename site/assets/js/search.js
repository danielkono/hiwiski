// The search page: Pagefind's interface over the index built with the site. It reads
// the page's language and searches only the pages in it. Nothing leaves the browser.
// No images: the pages have none to show, and their empty space took a third of the
// width beside every result.
window.addEventListener('DOMContentLoaded', () => {
  if (typeof PagefindUI === 'undefined') return;
  new PagefindUI({
    element: '#search',
    showSubResults: true,
    showImages: false,
    resetStyles: false,
  });
});
