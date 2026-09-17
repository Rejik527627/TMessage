/* ============================================================
   TMessage · Liquid Glass — логика интерфейса
   Порт из AndroidLiquidGlass (AGSL-шейдеры: SDF-преломление,
   дисперсия, highlight — упрощены до CSS-фильтров и бликов).
   ============================================================ */
(function () {
  'use strict';

  var items = Array.prototype.slice.call(document.querySelectorAll('.glass-item'));
  var indicator = document.querySelector('.glass-indicator');
  var player = document.getElementById('playerContent');

  // ---------- Контент вкладок ----------
  var content = {
    home: {
      title: 'TMessage',
      sub: 'Добро пожаловать',
      img: 'https://images.unsplash.com/photo-1619983081593-e2ba5b543168?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=400'
    },
    chats: {
      title: 'Чаты',
      sub: '12 новых сообщений',
      img: 'https://images.unsplash.com/photo-1517841905240-472988babdf9?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=400'
    },
    contacts: {
      title: 'Контакты',
      sub: '48 друзей',
      img: 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=400'
    },
    settings: {
      title: 'Настройки',
      sub: 'Профиль и безопасность',
      img: 'https://images.unsplash.com/photo-1518770660439-4636190af475?crop=entropy&cs=tinysrgb&fit=max&fm=jpg&q=80&w=400'
    }
  };

  // ---------- Скользящий индикатор-пилюля ----------
  function moveIndicator(el) {
    var parentRect = el.parentElement.getBoundingClientRect();
    var rect = el.getBoundingClientRect();
    indicator.style.left = (rect.left - parentRect.left) + 'px';
    indicator.style.width = rect.width + 'px';
  }

  // ---------- Jelly-анимация (кейфреймы из style.css) ----------
  function jelly(el) {
    el.classList.remove('jelly');
    void el.offsetWidth; // reflow — перезапуск
    el.classList.add('jelly');
  }

  // ---------- Плавная смена контента (blur/fade) ----------
  var switching = false;

  function setContent(data) {
    var inner = player.querySelector('.player__inner');
    if (!inner || switching) return;
    switching = true;
    inner.classList.add('player__inner--out');
    setTimeout(function () {
      inner.innerHTML =
        '<div class="player__thumb">' +
        '<img class="player__img" src="' + data.img + '" alt="">' +
        '<div class="player__legend">' +
        '<h3 class="player__legend__title">' + data.title + '</h3>' +
        '<span class="player__legend__sub-title">' + data.sub + '</span>' +
        '</div></div>';
      inner.classList.remove('player__inner--out');
      inner.classList.add('player__inner--in');
      setTimeout(function () {
        inner.classList.remove('player__inner--in');
        switching = false;
      }, 260);
    }, 140);
  }

  function activate(el) {
    items.forEach(function (i) { i.classList.remove('glass-item--active'); });
    el.classList.add('glass-item--active');
    moveIndicator(el);
    jelly(el);
    var data = content[el.dataset.tab];
    if (data) setContent(data);
  }

  activate(items[0]);

  items.forEach(function (item) {
    item.addEventListener('click', function () { activate(item); });
  });

  window.addEventListener('resize', function () {
    var active = document.querySelector('.glass-item--active');
    if (active) moveIndicator(active);
  });

  // ---------- «Жидкий» блик: спекуляр следует за курсором ----------
  // Аналог AGSL lens: световое пятно-преломление под указателем
  document.querySelectorAll('.glass-container').forEach(function (glass) {
    var spec = glass.querySelector('.glass-specular');
    if (!spec) return;
    glass.addEventListener('pointermove', function (e) {
      var r = glass.getBoundingClientRect();
      var x = ((e.clientX - r.left) / r.width) * 100;
      var y = ((e.clientY - r.top) / r.height) * 100;
      spec.style.background =
        'radial-gradient(circle at ' + x + '% ' + y + '%, rgba(255,255,255,.4), transparent 55%)';
    });
    glass.addEventListener('pointerleave', function () {
      spec.style.background = '';
    });
  });

  // ---------- Стеклянный switch: пружинка бегунка при клике ----------
  document.querySelectorAll('.switch__input').forEach(function (input) {
    input.addEventListener('change', function () {
      var label = input.closest('.switch');
      var thumb = label && label.querySelector('.switch__thumb');
      if (thumb) jelly(thumb);
    });
  });
})();
