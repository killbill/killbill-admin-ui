# frozen_string_literal: true

# Kill Bill supports Nano (XNO) as a non-ISO currency next to BTC, rounded to 6 decimal places
# (Currency.XNO in killbill-api, "XNO,-1,6" in Kill Bill's CurrencyDataExtension.csv). Register it with the
# money gem using the same precision, so that XNO amounts are formatted as XNO (Kaui::Base.to_money would
# otherwise fall back to USD for a currency the gem does not know).
Money::Currency.register(
  priority: 100,
  iso_code: 'XNO',
  name: 'Nano',
  symbol: 'Ӿ',
  disambiguate_symbol: 'XNO',
  alternate_symbols: [],
  subunit: 'Micro',
  subunit_to_unit: 1_000_000,
  symbol_first: true,
  html_entity: '&#x04FE;',
  decimal_mark: '.',
  thousands_separator: ',',
  iso_numeric: '',
  smallest_denomination: 1
)
