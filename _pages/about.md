---
layout: about
title: about
permalink: /
subtitle: ""
personal_home: true

selected_papers: false
social: false

announcements:
  enabled: false

latest_posts:
  enabled: false
  scrollable: false
  limit: 2
---

<style data-personal-style>
  .happy-rainbow { white-space: normal; }
  .happy-rainbow span:nth-child(5n + 1) { color: #d73651; }
  .happy-rainbow span:nth-child(5n + 2) { color: #bd6500; }
  .happy-rainbow span:nth-child(5n + 3) { color: #25813b; }
  .happy-rainbow span:nth-child(5n + 4) { color: #2778cb; }
  .happy-rainbow span:nth-child(5n + 5) { color: #9b49c5; }
  [role="main"].container { max-width: min(81vw,75rem); margin-top: 3rem; }
  @media (max-width: 1120px) {
    [role="main"].container { max-width: min(94vw,58rem); }
  }
  @media (max-width: 680px) {
    [role="main"].container { max-width: 100%; margin-top: 1.45rem; }
  }
  .about-download {
    display: flex;
    align-items: center;
    gap: clamp(.75rem, 2vw, 2rem);
    padding-left: .35rem;
    margin-right: auto;
    position: relative;
  }
  .about-download button {
    padding: 0;
    min-height: 44px;
    font: 1.08rem var(--book);
    color: inherit;
    border: 0;
    background: none;
    cursor: pointer;
  }
  .about-download button:hover { color: var(--global-theme-color); }
  .about-download button:disabled { opacity: .5; cursor: wait; }
  .about-download-status {
    position: absolute;
    top: 100%;
    left: 0;
    font: .8rem/1.5 var(--reading);
    background: var(--global-bg-color);
    width: max-content;
    max-width: 70vw;
  }

  /* The title, links and two quotations stay together in the document.
     Small screens give the links and quotations the full width below the name. */
  .post {
    --ongoing-duration-color: #b509ac;
    --settle: 240ms cubic-bezier(.22,1,.36,1);
  }
  html[data-theme="dark"] .post { --ongoing-duration-color: #fa92f3; }
  .post-header.profile-header {
    display: grid;
    grid-template-columns: minmax(0,1fr) clamp(12rem,19.5vw,17.5rem);
    align-items: center;
    gap: clamp(1.5rem,5vw,5rem);
    padding: 0 clamp(.75rem,4.5vw,4.25rem) 0 clamp(.25rem,1vw,1.1rem);
    margin: 0 0 clamp(1.8rem,3vw,3rem);
  }
  .profile-intro { display: grid; min-width: 0; gap: clamp(1rem,2vw,1.9rem); }
  .profile-header .post-title {
    margin: 0;
    display: flex;
    align-items: baseline;
    gap: .15em .27em;
    flex-wrap: wrap;
    color: var(--global-text-color);
    font: 400 clamp(3.6rem,8.1vw,7.55rem)/.95 var(--display);
    letter-spacing: -.026em;
  }
  .name-latin { white-space: nowrap; }
  .chinese-name {
    display: inline-flex;
    align-items: center;
    font: 500 clamp(1.35rem,2.35vw,2.25rem)/1.2 "Songti SC", "Noto Serif CJK SC", serif;
    letter-spacing: .04em;
    white-space: nowrap;
  }
  .name-pronunciation {
    display: inline-grid;
    place-items: center;
    min-width: 44px;
    height: 44px;
    margin-left: .18em;
    background: none;
    padding: 0;
    border: 0;
    font-size: clamp(1.05rem,1.55vw,1.45rem);
    color: var(--global-theme-color);
    cursor: pointer;
    transition: transform 160ms ease;
  }
  .name-pronunciation:hover { transform: scale(1.1); }
  .name-pronunciation .fa-wave-square, .name-pronunciation.is-playing .fa-volume-high { display: none; }
  .name-pronunciation.is-playing .fa-wave-square { display: inline-block; animation: voice 360ms ease-in-out infinite alternate; }
  @keyframes voice { from { transform: scaleY(.55); } to { transform: scaleY(1.12); } }

  .intro-links {
    display: flex;
    align-items: center;
    justify-content: space-between;
    width: min(100%, 34rem);
    margin-left: -.25rem;
  }
  .intro-links a {
    position: relative;
    display: inline-flex;
    align-items: center;
    justify-content: center;
    flex: 0 1 44px;
    height: 44px;
    color: var(--global-text-color);
    font-size: clamp(1.4rem,2.15vw,2rem);
    text-decoration: none;
  }
  .intro-links .contact-brand-icon { width: 1em; height: 1em; }
  .intro-links a > * { transition: transform 170ms ease-out; }
  .intro-links a:is(:hover,:focus-visible) > * { transform: translateY(-2px) scale(1.09); }
  .intro-links a::after {
    content: attr(data-tip);
    pointer-events: none;
    position: absolute;
    z-index: 3;
    top: calc(100% + 2px);
    left: 50%;
    transform: translate(-50%, 3px);
    font: 500 .74rem/1.5 var(--reading);
    padding: .12rem .55rem;
    background: var(--global-text-color);
    color: var(--global-bg-color);
    white-space: nowrap;
    border-radius: .25rem;
    visibility: hidden;
    opacity: 0;
    transition: opacity .13s, transform .13s;
  }
  .intro-links a:first-child::after { left: 70%; }
  .intro-links a:focus-visible::after { visibility: visible; opacity: 1; transform: translate(-50%,0); }
  @media (hover: hover) {
    .intro-links a:hover::after { visibility: visible; opacity: 1; transform: translate(-50%,0); transition-delay: .25s; }
  }
  .personal-motto {
    display: grid;
    gap: .7em;
    font: italic clamp(1.3rem,2.18vw,2.05rem)/1.27 var(--book);
    letter-spacing: -.01em;
  }
  .personal-motto p {
    margin: 0;
    padding: .14em 0 .14em .62em;
    border-left: 2px solid var(--global-theme-color);
    text-wrap: balance;
  }
  .personal-motto a { color: inherit; text-decoration: none; }
  .personal-motto a:is(:hover,:focus-visible) { color: var(--global-theme-color); }
  .motto-end { white-space: nowrap; }
  .motto-spark { font-size: .58em; color: var(--global-theme-color); vertical-align: .18em; margin-left: .5em; }
  .personal-motto a:hover .motto-spark { color: var(--ember); }

  /* The portrait uses the original bitmap and a native, keyboard-accessible range. */
  .profile-header .profile {
    position: relative;
    float: none;
    margin: 0;
    width: 100%;
    min-width: 0;
  }
  .portrait-frame { position: relative; aspect-ratio: 1; overflow: hidden; touch-action: pan-y; cursor: grab; }
  .portrait-frame.is-dragging { cursor: grabbing; }
  .portrait-rail {
    display: flex;
    height: 100%;
    transform: translateX(calc(var(--portrait-index,0) * -100%));
    transition: transform var(--settle);
  }
  .portrait-panel { flex: 0 0 100%; min-width: 0; transition: transform var(--settle), opacity var(--settle); }
  .portrait-panel[aria-hidden="true"] { opacity: 0; }
  .portrait-panel img {
    display: block;
    width: 100%;
    height: 100%;
    object-fit: contain;
    user-select: none;
    box-shadow: none;
    pointer-events: none;
  }
  .portrait-panel .is-pixelated { image-rendering: pixelated; }
  .portrait-expand {
    display: grid;
    place-items: center;
    position: absolute;
    top: .2rem;
    right: .2rem;
    width: 36px;
    height: 36px;
    color: #201c1b;
    background: transparent;
    text-shadow: 0 0 4px #fff;
    font-size: 1rem;
    text-decoration: none;
  }
  .portrait-expand:hover { text-decoration: none; color: #861c36; background: #fff; }
  .portrait-marks { position: absolute; inset: 0 0 auto; aspect-ratio: 1; pointer-events: none; }
  .portrait-mark {
    position: absolute;
    font-size: 1rem;
    color: var(--global-text-color-light);
    opacity: .65;
    pointer-events: none;
    -webkit-text-stroke: 1px var(--global-bg-color);
  }
  .portrait-mark:nth-child(odd) { left: -1.5rem; }
  .portrait-mark:nth-child(even) { right: -1.5rem; }
  .portrait-mark:nth-child(-n+2) { top: -1.4rem; }
  .portrait-mark:nth-child(n+3) { bottom: -1.4rem; }
  .portrait-control { display: grid; grid-template-columns: 1fr auto; align-items: center; column-gap: 1rem; }
  .portrait-caption {
    padding-top: .8rem;
    text-align: center;
    grid-column: 1/-1;
    font: 1.12rem/1.4 var(--book);
  }
  .portrait-count { font: 1.1rem "Times New Roman",serif; font-variant-numeric: tabular-nums; }
  .portrait-slider { position: relative; height: 44px; }
  .portrait-track {
    position: absolute;
    inset: 50% 9px auto;
    height: 1px;
    background: var(--global-divider-color);
    pointer-events: none;
  }
  .portrait-fill { background: var(--global-theme-color); height: 100%; width: var(--position,0%); transition: width var(--settle); }
  .portrait-stops { position: absolute; inset: 0; display: flex; align-items: center; justify-content: space-between; }
  .portrait-stop { width: 8px; height: 8px; border-radius: 50%; background: var(--global-divider-color); margin: -4px; }
  .portrait-knob {
    position: absolute;
    left: var(--position,0%);
    top: 50%;
    width: 17px;
    height: 17px;
    background: var(--global-bg-color);
    border: 2px solid var(--global-theme-color);
    border-radius: 50%;
    transform: translate(-50%, -50%);
    transition: left var(--settle), scale 150ms ease;
  }
  .portrait-toggle { position: absolute; inset: 0; width: 100%; height: 100%; opacity: 0; margin: 0; cursor: grab; }
  .portrait-slider:has(:focus-visible) { outline: 2px solid var(--global-theme-color); outline-offset: -2px; }
  .portrait-slider:hover .portrait-knob { scale: 1.08; }
  .portrait-slider.is-dragging .portrait-toggle { cursor: grabbing; }
  .is-dragging :is(.portrait-rail,.portrait-panel,.portrait-knob,.portrait-fill) { transition: none; }
  .portrait-embers {
    position: absolute;
    top: 21%;
    right: 26%;
    pointer-events: none;
    color: var(--ember);
  }
  .portrait-embers i { position: absolute; font-size: clamp(4px,.5vw,8px); }
  .contact-note {
    display: flex;
    justify-content: space-between;
    align-items: center;
    flex-wrap: wrap;
    gap: .45rem 1.5rem;
    border-block: 1px solid var(--global-divider-color);
    padding: clamp(1rem,1.35vw,1.35rem) .7rem;
    font-family: var(--book);
  }
  .contact-note-title { font-size: clamp(1.15rem,1.87vw,1.75rem); line-height: 1.38; margin: 0; letter-spacing: -.01em; text-wrap: balance; }
  .contact-word-happy, .contact-word-lucky, .contact-word-grateful, .contact-word-humbled { color: var(--global-theme-color); }
  .contact-amp, .contact-note-aside { color: var(--global-text-color-light); }
  .contact-note-aside { margin: .18em 0 0; font-size: clamp(.95rem,1.3vw,1.2rem); }
  .contact-note-nowrap { color: inherit; }
  .contact-note-nowrap, .contact-note-ending { white-space: nowrap; }
  .contact-note-actions { display: flex; gap: clamp(1.5rem,3vw,3rem); }
  .contact-note-actions a {
    display: inline-flex;
    align-items: center;
    min-height: 44px;
    font-size: clamp(1rem,1.43vw,1.3rem);
    color: inherit;
    text-decoration: none;
  }
  .contact-note-actions a span {
    text-decoration: underline;
    text-decoration-color: var(--global-theme-color);
    text-underline-offset: .32em;
    text-decoration-thickness: 1px;
  }
  .contact-note-actions i { font-size: .72em; margin-left: .2em; rotate: 45deg; transition: transform 160ms ease; }
  .contact-note-actions a:hover { text-decoration: none; color: var(--global-theme-color); }
  .contact-note-actions a:hover i { transform: translateY(-3px); }

  .home-section {
    --card-rule: var(--global-divider-color);
    --card-border: var(--card-rule);
    --card-accent: var(--global-theme-color);
    --card-muted: var(--global-text-color-light);
    --card-fill: var(--global-theme-color);
    --card-track: var(--global-divider-color);
    --card-inset: var(--global-bg-color);
    border-bottom: 1px solid var(--card-rule);
  }
  .home-section > summary {
    display: flex;
    align-items: center;
    gap: clamp(.6rem,1.3vw,1.25rem);
    min-height: clamp(3.8rem,5.15vw,4.9rem);
    padding: .25rem .25rem;
    color: inherit;
    list-style: none;
    cursor: pointer;
    transition: color 160ms;
  }
  .contact-note + .home-section { margin-top: .7rem; }
  .home-section > summary::-webkit-details-marker { display: none; }
  .home-section > summary h2 {
    margin: 0;
    color: inherit;
    font: 400 clamp(1.6rem,2.8vw,2.65rem)/1.16 var(--display);
    letter-spacing: -.016em;
  }
  .home-section:is([open],:focus-within) > summary,
  .home-section > summary:hover { color: var(--global-theme-color); }
  .home-section > summary i {
    color: var(--global-theme-color);
    margin-left: auto;
    font-size: clamp(.97rem,1.3vw,1.25rem);
    transition: transform 180ms ease-out;
    -webkit-text-stroke: .7px var(--global-bg-color);
  }
  .home-section[open] > summary i { transform: rotate(180deg); }
  .home-section[open] > summary i::before { content: "\f068"; }
  .home-section > :last-child:not(summary) { margin-bottom: 1.8rem; }
  .section-aside {
    min-width: 0;
    color: var(--card-muted);
    font: italic clamp(.88rem,1.35vw,1.25rem)/1.25 var(--book);
  }
  .section-emoji { font-style: normal; font-size: .88em; }
  @supports (interpolate-size: allow-keywords) {
    .post:not(.about-export-copy) .home-section::details-content {
      interpolate-size: allow-keywords;
      block-size: 0;
      opacity: 0;
      overflow: clip;
      transition: block-size 220ms ease-out, opacity 170ms ease, content-visibility 220ms allow-discrete;
    }
    .post:not(.about-export-copy) .home-section[open]::details-content { block-size: auto; opacity: 1; }
  }
  .about-export-copy .home-section > summary { color: inherit; }
  .about-export-copy .home-section > summary i { display: none; }
  .post :focus-visible, #navbar :focus-visible { outline: 2px solid var(--global-theme-color); outline-offset: 3px; }

  @media (min-width: 901px) and (max-height: 900px) {
    [role="main"].container { margin-top: clamp(1.65rem,3.5vh,2rem); }
    .post-header.profile-header { grid-template-columns: minmax(0,1fr) clamp(11.5rem,26vh,14.5rem); margin-bottom: 1.3rem; }
    .profile-header .post-title { font-size: clamp(4.6rem, min(7.6vw,11.8vh),6.6rem); }
    .profile-intro { gap: clamp(.95rem,2vh,1.25rem); }
    .personal-motto { font-size: clamp(1.28rem, min(2.05vw,3.2vh),1.75rem); gap: .5em; }
    .contact-note { padding-block: .85rem; }
    .contact-note-title { font-size: clamp(1.2rem,1.7vw,1.5rem); }
    .contact-note + .home-section { margin-top: .3rem; }
    .home-section > summary { min-height: clamp(3.45rem,7.35vh,4.1rem); }
    .home-section > summary h2 { font-size: clamp(1.8rem,3.85vh,2.2rem); }
  }
  @media (max-width: 900px) {
    .post-header.profile-header { grid-template-columns: minmax(0,1fr) clamp(10rem,23vw,12rem); padding-right: 1rem; }
    .portrait-marks { position: absolute; inset: 0 0 auto; aspect-ratio: 1; pointer-events: none; }
  .portrait-mark { display: none; }
    .intro-links { max-width: 25rem; }
    .profile-header .post-title { font-size: clamp(3rem,7.4vw,4.5rem); }
    .contact-note-actions { gap: 1rem; }
    .contact-note-title { font-size: 1.17rem; }
  }
  @media (max-width: 680px) {
    .post-header.profile-header { grid-template-columns: minmax(0,1fr) clamp(6rem,28vw,10rem); padding: 0; gap: .85rem 1rem; margin-bottom: 1.5rem; }
    .profile-intro { display: contents; }
    .profile-header .profile { grid-column: 2; grid-row: 1; }
    .profile-header .post-title { display: grid; font-size: clamp(2.5rem,12.4vw,4.5rem); gap: .2em; align-content: center; }
    .chinese-name { font-size: clamp(1.3rem,4.8vw,1.65rem); }
    .portrait-expand { font-size: .75rem; width: 28px; height: 28px; top: 0; right: 0; }
    .portrait-count { display: none; }
    .portrait-control { display: block; }
    .portrait-caption { display: block; font-size: clamp(.73rem,2.7vw,.9rem); padding-top: .32rem; }
    .portrait-slider { height: 40px; }
    .portrait-knob { height: 14px; width: 14px; }
    .portrait-stop { height: 6px; width: 6px; margin: -3px; }
    .intro-links, .personal-motto { grid-column: 1/-1; }
    .intro-links { max-width: 30rem; margin: 0; }
    .intro-links a { font-size: clamp(1.22rem,5.5vw,1.5rem); }
    .personal-motto { font-size: clamp(1.14rem,5vw,1.4rem); gap: .55em; }
    .contact-note { padding: .9rem 0 .4rem; }
    .contact-note + .home-section { margin-top: 0; }
    .contact-note-actions { gap: 1.75rem; }
    .contact-note-aside { font-size: .94rem; }
    .home-section > summary { padding: .2rem 0; }
    .home-section > summary h2 { font-size: clamp(1.45rem,6.5vw,1.85rem); }
    .section-aside { font-size: clamp(.77rem,3.55vw,1rem); }
    .experience-entry .experience-entry-header { flex-direction: column; align-items: flex-start; }
    .about-export-copy .post-header.profile-header { display: flex; flex-direction: column; }
    .about-export-copy .profile-intro { display: grid; width: 100%; }
    .about-export-copy .profile-header .profile { width: 8rem; }
    .about-export-copy .profile-header .post-title { display: flex; }
    .about-export-copy .intro-links a { font-size: 1.15rem; }
  }
  @media (prefers-reduced-motion: reduce) {
    .post *, .post *::before, .post *::after, .home-section::details-content {
      animation: none !important;
      transition: none !important;
    }
    .intro-links a:is(:hover,:focus-visible) > *, .name-pronunciation:hover, .contact-note-actions a:hover i { transform: none; }
  }
  .mbti-form { margin: 0; }
  .mbti-playground {
    min-width: 0;
    margin: 0;
    padding: 0;
    border: 0;
  }
  .mbti-choice {
    position: absolute;
    width: 1px;
    height: 1px;
    padding: 0;
    border: 0;
    overflow: hidden;
    clip-path: inset(50%);
  }
  .mbti-date-tab {
    display: inline-flex;
    align-items: center;
    justify-content: center;
    min-height: 2.75rem;
    margin: 0 .8rem .6rem 0;
    padding: .35rem .1rem;
    border-bottom: 2px solid transparent;
    color: var(--card-muted);
    font-size: .92rem;
    min-width: 44px;
    cursor: pointer;
  }
  .mbti-date-tab:hover { color: var(--global-text-color); }
  .mbti-choice:checked + .mbti-date-tab {
    border-bottom-color: var(--card-fill);
    color: var(--global-theme-color);
    font-weight: 500;
  }
  .mbti-choice:focus-visible + .mbti-date-tab {
    outline: 2px solid var(--global-theme-color);
    outline-offset: 3px;
  }
  .mbti-panel { display: none; grid-template-columns: minmax(8rem, 1fr) minmax(0, 2fr); gap: 1.5rem; align-items: center; }
  {% for snapshot in site.data.mbti %}
  #mbti-{{ snapshot.year }}:checked ~ .mbti-panels .mbti-panel-{{ snapshot.year }}{% unless forloop.last %},{% endunless %}
  {% endfor %} { display: grid; }
  .mbti-label { margin: 0 0 .4rem; color: var(--card-muted); font-size: .7rem; letter-spacing: .04em; text-transform: uppercase; }
  .mbti-type { margin: 0 0 .3rem; font-size: clamp(1.9rem,3vw,2.7rem); font-weight: 500; letter-spacing: -.035em; line-height: 1.2; }
  .mbti-type a { color: var(--global-theme-color); text-decoration: none; }
  .mbti-type a:hover { text-decoration: underline; text-decoration-thickness: 1px; text-underline-offset: .15em; }
  .mbti-type a::after { content: "↗"; display: inline-block; margin-left: .35rem; color: var(--card-muted); font-size: .8rem; vertical-align: top; }
  .mbti-date { color: var(--card-muted); font-size: .8rem; font-variant-numeric: tabular-nums; }
  .mbti-traits { display: grid; gap: .75rem; margin: 0; padding: 0 .45rem 0 0; list-style: none; }
  .mbti-traits li { display: grid; grid-template-columns: minmax(8.75rem, 1fr) minmax(2rem, 1fr); align-items: center; gap: 1rem; }
  .mbti-trait-label { display: flex; justify-content: space-between; gap: .65rem; font-size: .91rem; line-height: 1.4; }
  .mbti-trait-label > span { color: var(--card-muted); }
  .mbti-trait-label strong { font-weight: 500; font-variant-numeric: tabular-nums; }
  .mbti-track { height: 1px; background: var(--card-track); }
  .mbti-track span { display: block; position: relative; height: 100%; background: var(--card-fill); }
  .mbti-track span::after { content: ""; position: absolute; right: -5px; top: -4.5px; width: 10px; height: 10px; border-radius: 50%; background: var(--card-fill); }
  .about-export-copy .mbti-choice, .about-export-copy .mbti-date-tab { display: none; }
  .about-export-copy .mbti-panels { display: grid; gap: 1.5rem; }
  .about-export-copy .mbti-panel { display: grid; }
  .about-export-copy .mbti-panel + .mbti-panel { border-top: 1px solid var(--card-rule); padding-top: 1.5rem; }
  @media (max-width: 540px) {
    .mbti-panel { grid-template-columns: minmax(0, 1fr); gap: .85rem; }
    .mbti-identity { display: flex; align-items: baseline; justify-content: space-between; gap: .5rem; flex-wrap: wrap; }
    .mbti-label { display: none; }
    .mbti-type { margin-bottom: 0; font-size: 1.5rem; }
    .mbti-traits li { grid-template-columns: minmax(8.75rem, 1fr) minmax(2rem, 1.2fr); gap: .75rem; }
  }

  #ma2026yuvionllm > .author,
  #qiu2026yuvion > .author {
    display: none;
  }

  .paper-role {
    margin: 0.25rem 0;
    color: var(--global-text-color-light);
    font-size: 0.9rem;
  }

  .experience-entry {
    padding: .2rem 0;
  }
  .experience-entry + .experience-entry {
    margin-top: 1.25rem;
    padding-top: 1.25rem;
    border-top: 1px solid var(--card-rule);
  }

  .experience-entry-header {
    display: flex;
    flex-wrap: wrap;
    align-items: baseline;
    justify-content: space-between;
    gap: 0.25rem 1rem;
  }

  .experience-entry h3 {
    margin: 0;
    font-size: 1rem;
    font-weight: 500;
  }

  .experience-entry .experience-meta {
    color: var(--card-muted);
    font-size: 0.85rem;
    line-height: 1.65;
  }

  .experience-entry p {
    margin: 0.4rem 0 0;
    font-size: .95rem;
    line-height: 1.65;
  }

  .experience-photo {
    max-width: 32rem;
    margin: 1rem auto 0;
    text-align: center;
  }

  .experience-photo a {
    display: inline-block;
    max-width: 100%;
    border-radius: 0.6rem;
  }

  .experience-photo a:focus-visible {
    outline: 2px solid var(--global-theme-color);
    outline-offset: 3px;
  }

  .experience-photo img {
    display: block;
    margin: 0 auto;
    width: auto;
    height: auto;
    max-width: 100%;
    max-height: 20rem;
    border-radius: 0.6rem;
  }

  .experience-days, .experience-duration-estimate {
    font-variant-numeric: tabular-nums;
  }
  .experience-days.is-ongoing {
    color: var(--ongoing-duration-color);
    font-weight: 500;
  }

  .paper-group,
  .individual-papers > ol.bibliography > li {
    margin: 1rem 0 0;
    padding: clamp(.85rem, 2.5vw, 1.25rem);
    border: 1px solid var(--card-border);
    border-radius: .65rem;
    background: var(--card-inset);
  }

  .individual-papers > ol.bibliography {
    padding-left: 0;
    list-style: none;
  }

  .paper-group h3 {
    margin-bottom: 0.35rem;
    font-size: 1.35rem;
  }

  .paper-group-statement {
    max-width: 48rem;
    padding: 0 0 .85rem;
    border-bottom: 1px solid var(--card-border);
    color: var(--card-muted);
    font-family: Georgia, "Times New Roman", serif;
    font-size: 0.9rem;
    font-style: italic;
    line-height: 1.65;
  }

  .paper-group-statement p:last-child {
    margin-bottom: 0;
  }

  .paper-group .publications {
    margin-top: 1rem;
  }
  .home-section .publications ol.bibliography { margin: 0; }
  .home-section .paper-group .publications ol.bibliography > li { margin: 0; padding: 0; }
  .home-section .publications .row { margin: 0; }
  .home-section .publications .row > .col-sm-10 { flex: 0 0 100%; max-width: 100%; padding: 0; }
  .home-section .publications ol.bibliography li .title { font-size: .95rem; font-weight: 500; line-height: 1.5; }
  .home-section .publications .author, .home-section .publications .periodical { font-size: .85rem; line-height: 1.65; }
  .home-section .publications .links { margin-top: .5rem; }
  .home-section .publications ol.bibliography li .links .btn { border-color: var(--card-border); border-radius: .3rem; background: var(--global-bg-color); }
  .home-section .publications ol.bibliography li .links .btn:hover { border-color: var(--card-accent); color: var(--card-accent); }
  .paper-group .bibliography + .bibliography { margin-top: 1rem !important; padding-top: 1rem; border-top: 1px solid var(--card-rule); }
</style>

<div class="about-download" data-html2canvas-ignore>
  <span class="about-download-status" role="status" aria-live="polite"></span>
  <button type="button" data-about-export="pdf" aria-label="Download full page as PDF">↓ PDF</button>
  <button type="button" data-about-export="png" aria-label="Download full page as PNG">↓ PNG</button>
</div>
<script defer src="{{ '/assets/about-export.js' | relative_url }}" data-export-assets="{{ '/assets/vendor/' | relative_url }}"></script>

<audio id="name-pronunciation-audio" preload="none">
  <source src="{{ '/assets/audio/yujian-li.m4a' | relative_url }}" type="audio/mp4">
</audio>

<script defer src="{{ '/assets/about-portrait.js' | relative_url }}"></script>

<div class="profile-intro" data-profile-intro>
  <h1 class="post-title"><span class="name-latin">{{ site.first_name }} {{ site.last_name }}</span> <span class="chinese-name" lang="zh-CN">李宇健<button class="name-pronunciation" type="button" title="Play pronunciation: Lǐ Yǔjiàn" aria-label="Play pronunciation of 李宇健"><i class="fa-solid fa-volume-high" aria-hidden="true"></i><i class="fa-solid fa-wave-square" aria-hidden="true"></i></button></span></h1>
</div>

{% assign default_portrait = site.data.portraits | first %}

<div class="profile" data-portrait-card>
  <div class="portrait-marks" aria-hidden="true" data-html2canvas-ignore>
    {% for mark in (1..4) %}<i class="portrait-mark fa-solid fa-plus"></i>{% endfor %}
  </div>
  <div class="portrait-frame">
    <div class="portrait-rail">
      {% for portrait in site.data.portraits %}
      <div class="portrait-panel" data-label="{{ portrait.label | escape }}" data-original="{{ portrait.image | relative_url }}" aria-hidden="{% if forloop.first %}false{% else %}true{% endif %}">
        {% assign display_image = portrait.preview | default: portrait.image | relative_url %}
        <img {% if forloop.first %}src="{{ display_image }}" fetchpriority="high"{% else %}data-src="{{ display_image }}"{% endif %} alt="Yujian Li — {{ portrait.label | escape }}" width="{{ portrait.width }}" height="{{ portrait.height }}" decoding="async"{% if portrait.pixelated %} class="is-pixelated"{% endif %}>
      </div>
      {% endfor %}
    </div>
  </div>
  <div class="portrait-control">
    <span class="portrait-caption" aria-live="polite">{{ default_portrait.label }}</span>
    <div class="portrait-slider"{% if site.data.portraits.size < 2 %} hidden{% endif %}>
      <div class="portrait-track" aria-hidden="true">
        <div class="portrait-fill"></div>
        <div class="portrait-stops">
          {% for portrait in site.data.portraits %}<span class="portrait-stop"></span>{% endfor %}
        </div>
        <div class="portrait-knob"></div>
      </div>
      <input type="range" min="0" max="{{ site.data.portraits.size | minus: 1 }}" step="0.001" value="0" class="portrait-toggle" aria-label="Portrait version" aria-valuetext="{{ default_portrait.label | escape }}">
    </div>
    <span class="portrait-count" data-html2canvas-ignore aria-hidden="true"><span>01</span> / {{ site.data.portraits.size | prepend: '0' | slice: -2, 2 }}</span>
  </div>
  <div class="portrait-embers" data-html2canvas-ignore aria-hidden="true"></div>
  <a class="portrait-expand" href="{{ default_portrait.image | relative_url }}" target="_blank" rel="noopener noreferrer" aria-label="Open current portrait image" title="Open full image"><i class="fa-solid fa-up-right-and-down-left-from-center" aria-hidden="true"></i></a>
</div>

<nav class="intro-links" aria-label="Contact and profiles">
  <a class="homepage-link" href="https://liyujian.cn" target="_blank" rel="noopener noreferrer" aria-label="Personal homepage" data-tip="Home"><i class="fa-solid fa-house" aria-hidden="true"></i></a>
  <a href="mailto:{{ site.data.socials.email }}" aria-label="Email" data-tip="Email"><i class="fa-solid fa-envelope" aria-hidden="true"></i></a>
  <a href="https://x.com/{{ site.data.socials.x_username }}" target="_blank" rel="noopener noreferrer" aria-label="X" data-tip="X"><i class="fa-brands fa-x-twitter" aria-hidden="true"></i></a>
  <a href="https://github.com/{{ site.data.socials.github_username }}" target="_blank" rel="noopener noreferrer" aria-label="GitHub" data-tip="GitHub"><i class="fa-brands fa-github" aria-hidden="true"></i></a>
  <a href="{{ site.data.socials.chatgpt_url | escape }}" target="_blank" rel="noopener noreferrer" aria-label="ChatGPT profile" data-tip="ChatGPT"><i class="fa-brands fa-openai" aria-hidden="true"></i></a>
  <!-- Monochrome Calendly mark, preserving the official geometry: https://calendly.com/media/favicon/icon.svg -->
  <a href="https://calendly.com/bebetterest/open-on-anything" target="_blank" rel="noopener noreferrer" aria-label="Calendly — Schedule a chat" data-tip="Calendly"><svg class="contact-brand-icon" xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="3 3 26 26" fill="currentColor" aria-hidden="true" focusable="false"><path d="M16.0001 28.5779C7.69694 28.5779 3.42236 25.488 3.42236 16.0004C3.42236 6.51285 7.69614 3.42236 16.0001 3.42236C24.3041 3.42236 28.5779 6.51187 28.5779 16.0004C28.5779 25.4889 24.3037 28.5779 16.0001 28.5779ZM22.8505 9.18627C18.4643 4.79925 11.8407 4.31045 8.05747 8.09356C4.27392 11.8771 4.76316 18.5005 9.14974 22.8866C13.5364 27.2737 20.1593 27.762 23.9425 23.9788C27.726 20.1953 27.2371 13.5723 22.8506 9.18619L22.8505 9.18627ZM16.0001 20.3382C17.7685 20.3382 19.2715 19.1249 19.8168 17.4368C19.865 17.2862 20.0042 17.184 20.162 17.184H22.0489C22.2106 17.184 22.3353 17.3251 22.3169 17.4859C21.9008 21.1848 19.7653 22.4363 16.0001 22.4363C11.7797 22.4363 9.60761 20.8641 9.60761 16.0361C9.60761 11.2082 11.7793 9.63632 16.0001 9.63632C19.7656 9.63632 21.9008 10.8875 22.3169 14.5868C22.3353 14.7475 22.2105 14.8888 22.0489 14.8888H20.162C20.0041 14.8888 19.865 14.7865 19.8168 14.6359C19.2715 12.9478 17.7689 11.7345 16.0001 11.7345C13.7715 11.7345 11.9649 13.6601 11.9649 16.0361C11.9649 18.412 13.7715 20.338 16.0001 20.338V20.3382Z"></path></svg></a>
  <a href="{{ '/feed.xml' | relative_url }}" aria-label="RSS" data-tip="RSS"><i class="fa-solid fa-square-rss" aria-hidden="true"></i></a>
</nav>

<div class="personal-motto">
  <p><a href="https://en.wikipedia.org/wiki/We_Are_All_Trying_Here" target="_blank" rel="noopener noreferrer">we are all trying here</a></p>
  <p><a href="https://plato.stanford.edu/entries/ayn-rand/" target="_blank" rel="noopener noreferrer">do not let your fire go out, spark by irreplaceable <span class="motto-end">spark<i class="motto-spark fa-solid fa-fire-flame-curved" aria-hidden="true"></i></span></a></p>
</div>

<aside class="contact-note" aria-label="Say hello">
  <div class="contact-note-copy">
    <p class="contact-note-title"><span class="contact-word-happy">Happy</span> <span class="contact-amp">&amp;</span> <span class="contact-word-lucky">lucky</span> <span class="contact-amp">&amp;</span> <span class="contact-word-pleased">pleased</span> <span class="contact-amp">&amp;</span> <span class="contact-word-grateful">grateful</span> <span class="contact-amp">&amp;</span> <span class="contact-word-humbled">humbled</span> <span class="contact-note-ending">to connect.</span></p>
    <p class="contact-note-aside">Fewer people, more words. <span class="contact-note-nowrap">Especially online. <span aria-hidden="true">🤖</span></span></p>
  </div>
  <div class="contact-note-actions">
    <a href="mailto:{{ site.data.socials.email }}"><span>Email me</span><i class="fa-solid fa-arrow-up" aria-hidden="true"></i></a>
    <a href="https://calendly.com/bebetterest/open-on-anything" target="_blank" rel="noopener noreferrer" aria-label="Book a chat on Calendly"><span>Calendly</span><i class="fa-solid fa-arrow-up" aria-hidden="true"></i></a>
  </div>
</aside>

<details class="home-section mbti-history">
  <summary><h2 id="mbti-heading">MBTI</h2><span class="section-aside">shape-shifting <span class="section-emoji" aria-hidden="true">🫠</span></span><i class="fa-solid fa-plus" aria-hidden="true"></i></summary>
  <form class="mbti-form">
  <fieldset class="mbti-playground">
    <legend class="sr-only">Choose a personality snapshot</legend>
    {% for snapshot in site.data.mbti %}
    <input class="mbti-choice" type="radio" name="mbti-snapshot" id="mbti-{{ snapshot.year }}"{% if forloop.first %} checked{% endif %}>
    <label class="mbti-date-tab" for="mbti-{{ snapshot.year }}">{{ snapshot.year }}{% if forloop.first %} · latest{% endif %}</label>
    {% endfor %}
    <div class="mbti-panels">
      {% for snapshot in site.data.mbti %}
      <section class="mbti-panel mbti-panel-{{ snapshot.year }}" aria-labelledby="mbti-type-{{ snapshot.year }}">
        <div class="mbti-identity">
          <p class="mbti-label">{{ snapshot.label }}</p>
          <h3 class="mbti-type" id="mbti-type-{{ snapshot.year }}"><a href="{{ snapshot.url }}" target="_blank" rel="noopener noreferrer" aria-label="Open {{ snapshot.year }} {{ snapshot.type }} result">{{ snapshot.type }}</a></h3>
          <time class="mbti-date" datetime="{{ snapshot.date }}">{{ snapshot.date | date: '%Y.%m.%d' }}</time>
        </div>
        <ul class="mbti-traits">
          {% for trait in snapshot.traits %}
          <li>
            <div class="mbti-trait-label"><span>{{ trait.name }}</span><strong>{{ trait.value }}%</strong></div>
            <div class="mbti-track" aria-hidden="true"><span style="width: {{ trait.value }}%"></span></div>
          </li>
          {% endfor %}
        </ul>
      </section>
      {% endfor %}
    </div>
  </fieldset>
  </form>
</details>

<details class="home-section">
  <summary><h2>experience</h2><span class="section-aside">priceless treasures <span class="section-emoji" aria-hidden="true">💎</span></span><i class="fa-solid fa-plus" aria-hidden="true"></i></summary>
<section aria-label="Research experience">
  {% for job in site.data.cv.cv.sections.Experience %}
  <div class="experience-entry">
    <div class="experience-entry-header">
      <h3>{{ job.company }}</h3>
      <span class="experience-meta"><time datetime="{{ job.start_date }}">{{ job.start_date | date: '%b %-d, %Y' }}</time> – {% if job.end_date == 'Present' %}Present{% else %}<time datetime="{{ job.end_date }}">{{ job.end_date | date: '%b %-d, %Y' }}</time>{% endif %}<span class="experience-days" data-start-date="{{ job.start_date }}" data-end-date="{{ job.end_date }}"></span></span>
    </div>
    <div class="experience-meta">{{ job.position }}</div>
    {% if job.highlights and job.highlights.size > 0 %}
      {% assign highlight = job.highlights | first | escape %}
      {% assign greeting = 'Happy to meet c, wang, tensor, peixin, ziv... (Doomed without you all 💣).' %}
      {% assign escaped_greeting = greeting | escape %}
      {% capture rainbow_greeting %}<span class="happy-rainbow">{%- assign characters = greeting | split: '' -%}{%- for character in characters -%}<span>{{ character | escape }}</span>{%- endfor -%}</span>{% endcapture %}
      <p>{{ highlight | replace: escaped_greeting, rainbow_greeting }}</p>
    {% endif %}
    {% if job.photo %}
    <figure class="experience-photo">
      <a href="{{ job.photo.image | relative_url }}" target="_blank" rel="noopener noreferrer" aria-label="Open full-size {{ job.company | escape }} internship group photo">
        <img src="{{ job.photo.image | relative_url }}" alt="{{ job.photo.alt | escape }}" width="{{ job.photo.width }}" height="{{ job.photo.height }}" loading="lazy" decoding="async">
      </a>
    </figure>
    {% endif %}
  </div>
  {% endfor %}
</section>
</details>

<details class="home-section">
  <summary><h2>education</h2><i class="fa-solid fa-plus" aria-hidden="true"></i></summary>
<section aria-label="Education">
  {% for degree in site.data.cv.cv.sections.Education %}
  <div class="experience-entry">
    <div class="experience-entry-header">
      <h3>{{ degree.institution }}</h3>
      {% if degree.date_precision == 'year' %}
      <span class="experience-meta"><time datetime="{{ degree.start_date }}">{{ degree.start_date }}</time> – <time datetime="{{ degree.end_date }}">{{ degree.end_date }}</time>{% if degree.approximate_duration %}<span class="experience-duration-estimate"> ({{ degree.approximate_duration }})</span>{% endif %}</span>
      {% else %}
      <span class="experience-meta"><time datetime="{{ degree.start_date }}">{{ degree.start_date | date: '%b %-d, %Y' }}</time> – {% if degree.end_date == 'Present' %}Present{% else %}<time datetime="{{ degree.end_date }}">{{ degree.end_date | date: '%b %-d, %Y' }}</time>{% endif %}<span class="experience-days" data-start-date="{{ degree.start_date }}" data-end-date="{{ degree.end_date }}"></span></span>
      {% endif %}
    </div>
    {% if degree.description %}<p>{{ degree.description }}</p>{% else %}<p>{{ degree.studyType }} in {{ degree.area }}</p>{% endif %}
  </div>
  {% endfor %}
</section>
</details>

<details class="home-section">
  <summary><h2>papers</h2><span class="section-aside">recycle bin <span class="section-emoji" aria-hidden="true">🗑️</span></span><i class="fa-solid fa-plus" aria-hidden="true"></i></summary>
<p class="small text-muted"><sup>*</sup> Corresponding author · <sup>†</sup> Equal contribution</p>

{% capture rendered_papers %}
{% assign boxed_keys = '' | split: ',' %}
{% assign bottom_boxes = '' %}
{% for box in site.data.paper_boxes %}
{% capture box_content %}

<section class="paper-group" aria-label="Related papers">
  {% if box.before != empty %}
  <div class="paper-group-statement">{{ box.before | markdownify }}</div>
  {% endif %}
  <div class="publications">
    {% for paper_key in box.papers %}
      {% assign boxed_keys = boxed_keys | push: paper_key %}
      {% capture paper_content %}{% bibliography --group_by none --query @*[key={{paper_key}}]* %}{% endcapture %}
      {% if paper_key == 'ma2026yuvionllm' %}
        {{ paper_content | replace: '<div class="author">', '<div class="paper-role">Contributor</div><div class="author">' }}
      {% elsif paper_key == 'qiu2026yuvion' %}
        {{ paper_content | replace: '<div class="author">', '<div class="paper-role">Core Contributor</div><div class="author">' }}
      {% elsif paper_key == 'li2023spell' %}
        {{ paper_content | replace: 'based on a LLM</div>', 'based on <s>a</s> LLM</div>' }}
      {% else %}
        {{ paper_content }}
      {% endif %}
    {% endfor %}
  </div>
  {% if box.after != empty %}
  <div class="paper-group-statement">{{ box.after | markdownify }}</div>
  {% endif %}
</section>
{% endcapture %}
{% if box.position == 'bottom' %}
  {% assign bottom_boxes = bottom_boxes | append: box_content %}
{% else %}
  {{ box_content }}
{% endif %}
{% endfor %}

{% capture unboxed_query %}@{{ '*' }}[selected=true{% for paper_key in boxed_keys %} && key!={{paper_key}}{% endfor %}]{{ '*' }}{% endcapture %}

<div class="publications individual-papers">
  {% bibliography --group_by none --query {{unboxed_query}} %}
</div>

{{ bottom_boxes }}
{% endcapture %}

{% comment %}Keep official copyable citations separate from display names and author-role markers.{% endcomment %}
{% for citation in site.data.official_bibtex %}
{% capture entry_marker %}<div id="{{ citation[0] }}"{% endcapture %}
{% unless rendered_papers contains entry_marker %}{% continue %}{% endunless %}
{% assign entry_content = rendered_papers | split: entry_marker | last %}
{% comment %}Locate the first Bib block after this entry, not the final entry's block.{% endcomment %}
{% assign bib_parts = entry_content | split: '<div class="bibtex hidden">' %}
{% assign generated_bib = bib_parts[1] | split: '</div>' | first %}
{% capture official_bib %}<pre><code class="language-bibtex">{{ citation[1].bibtex | escape }}</code></pre>{% endcapture %}
{% if generated_bib and generated_bib != empty %}
{% assign rendered_papers = rendered_papers | replace: generated_bib, official_bib %}
{% endif %}
{% endfor %}
{{ rendered_papers }}

</details>

{% if site.posts.size > 0 %}

  <h2><a href="{{ '/blog/' | relative_url }}" style="color: inherit">latest posts</a></h2>

{% include latest_posts.liquid %}

{% endif %}

<script>
  (() => {
    // Calendar days in Shanghai; the starting date counts as day one.
    const formatter = new Intl.DateTimeFormat("en-US", {
      timeZone: "Asia/Shanghai", year: "numeric", month: "2-digit", day: "2-digit"
    });
    function calendarDate(value) {
      if (!/^\d{4}-\d{2}-\d{2}$/.test(value || "")) return NaN;
      const [year, month, day] = value.split("-").map(Number);
      const date = new Date(Date.UTC(year, month - 1, day));
      return date.getUTCFullYear() === year && date.getUTCMonth() === month - 1 && date.getUTCDate() === day ? date.getTime() : NaN;
    }
    const durationEntries = Array.from(document.querySelectorAll(".experience-days"), (label) => ({
      label,
      start: calendarDate(label.dataset.startDate),
      ongoing: !label.dataset.endDate || label.dataset.endDate.toLowerCase() === "present",
      end: calendarDate(label.dataset.endDate)
    }));
    const activeEntries = durationEntries.filter((entry) => entry.ongoing && Number.isFinite(entry.start));
    activeEntries.forEach(({ label }) => label.classList.add("is-ongoing"));
    function updateExperienceDays(entries) {
      const now = new Date();
      const parts = Object.fromEntries(formatter.formatToParts(now).map(({ type, value }) => [type, value]));
      const today = Date.UTC(Number(parts.year), Number(parts.month) - 1, Number(parts.day));
      entries.forEach(({ label, start, ongoing, end: fixedEnd }) => {
        const end = ongoing ? today : fixedEnd;
        const days = Math.floor((end - start) / 86400000) + 1;
        if (ongoing && Number.isFinite(start)) {
          // Date-only starts mean midnight in Beijing (UTC+08:00).
          const seconds = Math.floor((now.getTime() - (start - 8 * 3600000)) / 1000);
          if (seconds < 0) { label.textContent = ""; return; }
          const elapsedDays = Math.floor(seconds / 86400);
          const hours = String(Math.floor(seconds % 86400 / 3600)).padStart(2, "0");
          const minutes = String(Math.floor(seconds % 3600 / 60)).padStart(2, "0");
          const remainder = String(seconds % 60).padStart(2, "0");
          label.textContent = ` (${elapsedDays}d ${hours}h ${minutes}m ${remainder}s)`;
          label.title = "Elapsed time since midnight Beijing time on the starting date.";
        } else {
          label.textContent = Number.isFinite(days) && days > 0 && start <= today ? ` (${days} ${days === 1 ? "day" : "days"})` : "";
          label.title = "Calendar days, including both the starting and ending dates.";
        }
      });
    }
    updateExperienceDays(durationEntries);
    let timer;
    function scheduleNextSecond() {
      // Re-align every tick so scheduling delays do not accumulate.
      timer = setTimeout(() => {
        timer = undefined;
        if (document.hidden) return;
        updateExperienceDays(activeEntries);
        scheduleNextSecond();
      }, 1000 - (Date.now() % 1000));
    }
    function syncTimer() {
      clearTimeout(timer);
      timer = undefined;
      if (!document.hidden && activeEntries.length) {
        updateExperienceDays(activeEntries);
        scheduleNextSecond();
      }
    }
    document.addEventListener("visibilitychange", syncTimer);
    window.addEventListener("pagehide", () => clearTimeout(timer));
    window.addEventListener("pageshow", syncTimer);
    syncTimer();
  })();
</script>
