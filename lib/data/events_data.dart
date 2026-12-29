import '../models/game_event.dart';
import '../models/market_phase.dart';

/// Deck of 8 Macroeconomic news cards triggered at the start of a quarter.
List<GameEvent> createMacroEvents() {
  return const <GameEvent>[
    GameEvent(
      id: 'macro_cb_hike',
      title: 'Centrinis bankas kelia palūkanas',
      description:
          'Griežtesnė pinigų politika pabrangina skolinimąsi (+2% paskolų palūkanoms) ir spaudžia akcijų rinkas (-5% S&P 500).',
      type: EventType.macro,
      assetPriceModifiers: <String, double>{
        'sp500_etf': -0.05,
        'reit_fund': -0.04,
      },
      loanRateDelta: 0.02,
    ),
    GameEvent(
      id: 'macro_crypto_etf',
      title: 'Kripto ETF patvirtinimas',
      description:
          'Instituciniai investuotojai plūsta į kriptovaliutas – Bitcoin šauna į viršų (+25% BTC).',
      type: EventType.macro,
      assetPriceModifiers: <String, double>{
        'btc': 0.25,
      },
    ),
    GameEvent(
      id: 'macro_re_stagnation',
      title: 'NT rinkos sąstingis',
      description:
          'Sumažėjusi paklausa ir tuštėjantys biurai numuša nekilnojamojo turto fondų vertę (-10% NT fondui).',
      type: EventType.macro,
      assetPriceModifiers: <String, double>{
        'reit_fund': -0.10,
      },
    ),
    GameEvent(
      id: 'macro_tech_boom',
      title: 'Tech sektoriaus bumas',
      description:
          'Dirbtinio intelekto proveržis ir rekordiniai įmonių pelnai kelia akcijas (+15% S&P 500).',
      type: EventType.macro,
      assetPriceModifiers: <String, double>{
        'sp500_etf': 0.15,
      },
    ),
    GameEvent(
      id: 'macro_cb_cut',
      title: 'Centrinis bankas mažina palūkanas',
      description:
          'Atpigę pinigai skatina rinkos optimizmą (-1.5% paskolų palūkanoms, +5% S&P 500, +4% NT fondui).',
      type: EventType.macro,
      assetPriceModifiers: <String, double>{
        'sp500_etf': 0.05,
        'reit_fund': 0.04,
      },
      loanRateDelta: -0.015,
      forcedPhase: MarketPhase.bull,
    ),
    GameEvent(
      id: 'macro_safe_haven',
      title: 'Bėgimas į saugų užutėkį',
      description:
          'Geopolitinė įtampa skatina rinktis saugias priemones (+6% obligacijoms, -10% BTC).',
      type: EventType.macro,
      assetPriceModifiers: <String, double>{
        'gov_bonds': 0.06,
        'btc': -0.10,
      },
    ),
    GameEvent(
      id: 'macro_energy_shock',
      title: 'Energetikos kainų šokas',
      description:
          'Išaugusios energijos kainos lėtina ekonomiką (-6% S&P 500, -5% NT fondui, meškų fazė).',
      type: EventType.macro,
      assetPriceModifiers: <String, double>{
        'sp500_etf': -0.06,
        'reit_fund': -0.05,
      },
      forcedPhase: MarketPhase.bear,
    ),
    GameEvent(
      id: 'macro_global_rally',
      title: 'Globalus ekonomikos pagyvėjimas',
      description:
          'Stiprūs gamybos ir vartojimo rodikliai kelia visas rizikingas turto klases (+6% S&P 500, +8% BTC, +5% NT).',
      type: EventType.macro,
      assetPriceModifiers: <String, double>{
        'sp500_etf': 0.06,
        'btc': 0.08,
        'reit_fund': 0.05,
      },
    ),
  ];
}

/// Deck of 8 Life Event cards (4 simple events + 4 choice cards) drawn after quarterly cashflow.
List<GameEvent> createLifeEvents() {
  return const <GameEvent>[
    // Simple life events (4)
    GameEvent(
      id: 'life_car_repair',
      title: 'Netikėtas automobilio remontas',
      description:
          'Sugedo automobilio važiuoklė ir pavarų dėžė. Serviso sąskaita siekia 800 €.',
      type: EventType.life,
      cashDelta: -800.0,
      energyDelta: -5,
    ),
    GameEvent(
      id: 'life_annual_bonus',
      title: 'Metinė premija darbe',
      description:
          'Už puikius ketvirčio rezultatus vadovybė skyrė +1 000 € papildomą premiją.',
      type: EventType.life,
      cashDelta: 1000.0,
    ),
    GameEvent(
      id: 'life_tax_refund',
      title: 'GPM permokos grąžinimas',
      description:
          'Pateikus deklaraciją VMI grąžino 550 € mokesčių permoką tiesiai į jūsų sąskaitą.',
      type: EventType.life,
      cashDelta: 550.0,
    ),
    GameEvent(
      id: 'life_medical_bill',
      title: 'Skubus dantų gydymas',
      description:
          'Neplanuotas apsilankymas pas odontologą kainavo 600 € ir pareikalavo jėgų.',
      type: EventType.life,
      cashDelta: -600.0,
      energyDelta: -10,
    ),

    // Choice-based life events (4)
    GameEvent(
      id: 'life_pro_training',
      title: 'Brangūs kvalifikacijos mokymai',
      description:
          'Gavote kvietimą į intensyvius ekspertų mokymus. Jie kainuoja 1 200 €, bet ilgam padidins jūsų ketvirčio atlyginimą +300 €.',
      type: EventType.life,
      choices: <EventChoice>[
        EventChoice(
          id: 'pay_training',
          label: 'Apmokėti mokymus (-1 200 €, +300 € ketv. atlyginimui)',
          cashDelta: -1200.0,
          salaryDelta: 300.0,
          energyDelta: -10,
        ),
        EventChoice(
          id: 'skip_training',
          label: 'Praleisti (0 €)',
        ),
      ],
    ),
    GameEvent(
      id: 'life_side_hustle',
      title: 'Savaitgalio konsultavimo projektas',
      description:
          'Buvęs klientas siūlo papildomą projektą už 1 400 €, tačiau jis pareikalaus nemažai energijos.',
      type: EventType.life,
      choices: <EventChoice>[
        EventChoice(
          id: 'take_project',
          label: 'Priimti projektą (+1 400 €, -25% energijos)',
          cashDelta: 1400.0,
          energyDelta: -25,
        ),
        EventChoice(
          id: 'rest_instead',
          label: 'Pailsėti (+15% energijos)',
          energyDelta: 15,
        ),
      ],
    ),
    GameEvent(
      id: 'life_home_efficiency',
      title: 'Būsto energinis atnaujinimas',
      description:
          'Galite investuoti 1 500 € į šildymo ir elektros taupymo sprendimus, kurie nuolat sumažins būtinosias išlaidas 200 € per ketvirtį.',
      type: EventType.life,
      choices: <EventChoice>[
        EventChoice(
          id: 'upgrade_home',
          label: 'Investuoti (-1 500 €, -200 € ketv. išlaidoms)',
          cashDelta: -1500.0,
          expensesDelta: -200.0,
        ),
        EventChoice(
          id: 'skip_upgrade',
          label: 'Atsisakyti (0 €)',
        ),
      ],
    ),
    GameEvent(
      id: 'life_health_retreat',
      title: 'Sveikatingumo stovykla',
      description:
          'Savaitgalio poilsio ir sporto programa kainuoja 500 €, bet grąžina +35% energijos.',
      type: EventType.life,
      choices: <EventChoice>[
        EventChoice(
          id: 'join_retreat',
          label: 'Dalyvauti (-500 €, +35% energijos)',
          cashDelta: -500.0,
          energyDelta: 35,
        ),
        EventChoice(
          id: 'stay_home',
          label: 'Likti namuose (+5% energijos)',
          energyDelta: 5,
        ),
      ],
    ),
  ];
}

/// Combined deck of all 16+ Macro and Life event cards.
List<GameEvent> createAllEvents() => <GameEvent>[
      ...createMacroEvents(),
      ...createLifeEvents(),
    ];
