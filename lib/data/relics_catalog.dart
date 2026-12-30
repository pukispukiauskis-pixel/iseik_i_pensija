import '../models/relic.dart';

/// Catalog of the 4 passive Relics purchasable in the Black Market shop.
class RelicsCatalog {
  const RelicsCatalog._();

  static const Relic algoBot = Relic(
    type: RelicType.algoBot,
    name: 'Algoritminis botas',
    description: 'Kiekvienas ėjimas automatiškai prideda +0.5x Mult.',
    cost: 6,
    accentColorHex: 0xFF22D3EE,
  );

  static const Relic goldenParachute = Relic(
    type: RelicType.goldenParachute,
    name: 'Auksinis parašiutas',
    description:
        'Kartą per raundą apsaugo nuo Margin Call (rizika sustoja ties 95%).',
    cost: 7,
    accentColorHex: 0xFFFACC15,
  );

  static const Relic cryptoWhale = Relic(
    type: RelicType.cryptoWhale,
    name: 'Kripto banginis',
    description: 'Kiekviena sužaista korta su rizika prideda +400 € Base.',
    cost: 6,
    accentColorHex: 0xFFA855F7,
  );

  static const Relic coolMind = Relic(
    type: RelicType.coolMind,
    name: 'Šaltas protas',
    description: 'Kiekvieno ėjimo pradžioje rizika sumažėja -10%.',
    cost: 5,
    accentColorHex: 0xFF10B981,
  );

  static const List<Relic> all = <Relic>[
    algoBot,
    goldenParachute,
    cryptoWhale,
    coolMind,
  ];
}
