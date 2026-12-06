import { defineConfig, type DefaultTheme } from 'vitepress'

const repo = 'https://github.com/petrleocompel/unpubd'

/** The pages, in reading order, with their titles in both languages. */
const pages: { link: string; en: string; cs: string; group: 'start' | 'deploy' | 'run' }[] = [
  { link: '/quick-start', en: 'Quick start', cs: 'Rychlý start', group: 'start' },
  { link: '/usage', en: 'Using the registry', cs: 'Používání registru', group: 'start' },
  { link: '/authentication', en: 'Users and tokens', cs: 'Uživatelé a tokeny', group: 'start' },
  { link: '/docker-image', en: 'Docker image', cs: 'Docker image', group: 'deploy' },
  { link: '/deployment', en: 'Deployment variants', cs: 'Varianty nasazení', group: 'deploy' },
  { link: '/reverse-proxy', en: 'Reverse proxy and TLS', cs: 'Reverzní proxy a TLS', group: 'deploy' },
  { link: '/upstream-proxy', en: 'Upstream proxy (pub.dev)', cs: 'Upstream proxy (pub.dev)', group: 'deploy' },
  { link: '/configuration', en: 'Configuration reference', cs: 'Přehled konfigurace', group: 'deploy' },
  { link: '/operations', en: 'Operations and backup', cs: 'Provoz a zálohování', group: 'run' },
  { link: '/upgrade', en: 'Upgrade guide', cs: 'Návod na upgrade', group: 'run' },
  { link: '/cli', en: 'The unpubd command', cs: 'Příkaz unpubd', group: 'run' },
  { link: '/troubleshooting', en: 'Troubleshooting', cs: 'Řešení potíží', group: 'run' },
]

const groups = {
  start: { en: 'Getting started', cs: 'Začínáme' },
  deploy: { en: 'Deployment', cs: 'Nasazení' },
  run: { en: 'Running it', cs: 'Provoz' },
}

function sidebar(lang: 'en' | 'cs'): DefaultTheme.SidebarItem[] {
  const prefix = lang === 'en' ? '' : `/${lang}`
  return (Object.keys(groups) as (keyof typeof groups)[]).map((group) => ({
    text: groups[group][lang],
    items: pages
      .filter((page) => page.group === group)
      .map((page) => ({ text: page[lang], link: prefix + page.link })),
  }))
}

export default defineConfig({
  title: 'unpubd',
  // Served from https://petrleocompel.github.io/unpubd/
  base: '/unpubd/',
  cleanUrls: true,
  lastUpdated: true,
  // The quick start links to the registry it has just started.
  ignoreDeadLinks: 'localhostLinks',
  head: [['link', { rel: 'icon', type: 'image/svg+xml', href: '/unpubd/logo.svg' }]],

  locales: {
    root: {
      label: 'English',
      lang: 'en',
      description: 'Docker image and deployment guide for unpub, a self-hosted private Dart Pub server.',
      themeConfig: {
        nav: [
          { text: 'Quick start', link: '/quick-start' },
          { text: 'Configuration', link: '/configuration' },
          { text: 'Upgrade', link: '/upgrade' },
        ],
        sidebar: sidebar('en'),
        editLink: { pattern: `${repo}/edit/main/docs/:path`, text: 'Edit this page on GitHub' },
      },
    },
    cs: {
      label: 'Čeština',
      lang: 'cs',
      description: 'Docker image a návod na nasazení unpub, soukromého Dart Pub serveru na vlastním hostingu.',
      themeConfig: {
        nav: [
          { text: 'Rychlý start', link: '/cs/quick-start' },
          { text: 'Konfigurace', link: '/cs/configuration' },
          { text: 'Upgrade', link: '/cs/upgrade' },
        ],
        sidebar: sidebar('cs'),
        editLink: { pattern: `${repo}/edit/main/docs/:path`, text: 'Upravit tuto stránku na GitHubu' },
        outline: { label: 'Na této stránce' },
        docFooter: { prev: 'Předchozí', next: 'Další' },
        lastUpdated: { text: 'Naposledy upraveno' },
        langMenuLabel: 'Změnit jazyk',
        returnToTopLabel: 'Zpět nahoru',
        sidebarMenuLabel: 'Menu',
        darkModeSwitchLabel: 'Vzhled',
        lightModeSwitchTitle: 'Přepnout na světlý vzhled',
        darkModeSwitchTitle: 'Přepnout na tmavý vzhled',
        skipToContentLabel: 'Přejít na obsah',
        notFound: {
          title: 'Stránka nenalezena',
          quote: 'Tahle stránka neexistuje, nebo se přestěhovala.',
          linkLabel: 'Přejít na úvod',
          linkText: 'Zpět na úvod',
        },
      },
    },
  },

  themeConfig: {
    logo: '/logo.svg',
    outline: [2, 3],
    socialLinks: [{ icon: 'github', link: repo }],
    search: {
      provider: 'local',
      options: {
        locales: {
          cs: {
            translations: {
              button: { buttonText: 'Hledat', buttonAriaLabel: 'Hledat' },
              modal: {
                displayDetails: 'Zobrazit podrobnosti',
                resetButtonTitle: 'Vymazat hledání',
                backButtonTitle: 'Zavřít hledání',
                noResultsText: 'Nic nenalezeno pro',
                footer: { selectText: 'vybrat', navigateText: 'procházet', closeText: 'zavřít' },
              },
            },
          },
        },
      },
    },
  },
})
