import '../models/city_property.dart';

/// Purchasable Real Estate and Business buildings located in the NT & Business district.
List<CityProperty> createCityProperties() {
  return const <CityProperty>[
    CityProperty(
      id: 'prop_rental_apt',
      name: 'Nuomojamas butas',
      description:
          'Modernus miesto centro butas trumpalaikei ir ilgalaikei nuomai. Stabilios pasyvios pajamos kas ketvirtį.',
      basePrice: 18000.0,
      quarterlyPassiveIncome: 480.0,
      kind: CityPropertyKind.rentalApartment,
    ),
    CityProperty(
      id: 'prop_neon_cafe',
      name: 'Kavinė „Neon“',
      description:
          'Populiari futuristinė kavinė miesto biurų kvartale, generuojanti stiprų kasdienį pinigų srautą.',
      basePrice: 35000.0,
      quarterlyPassiveIncome: 1050.0,
      kind: CityPropertyKind.cafe,
    ),
    CityProperty(
      id: 'prop_solar_plant',
      name: 'Saulės elektrinė',
      description:
          'Miesto pakraščio švarios energijos parkas su ilgalaikėmis elektros tiekimo sutartimis.',
      basePrice: 60000.0,
      quarterlyPassiveIncome: 2050.0,
      kind: CityPropertyKind.solarPlant,
    ),
    CityProperty(
      id: 'prop_office_tower',
      name: 'Verslo centras',
      description:
          'Aukščiausios klasės neoninis biurų pastatas technologijų įmonėms – didžiausia pasyvioji grąža mieste.',
      basePrice: 95000.0,
      quarterlyPassiveIncome: 3500.0,
      kind: CityPropertyKind.officeTower,
    ),
  ];
}
