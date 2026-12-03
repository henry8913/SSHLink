/// Preview builds enable Pro automatically so every gated feature can be
/// tested on device. Public builds start on Free.
const proPreview = bool.fromEnvironment('PRO_PREVIEW');

const proMonthlyFallback = '4,99 €';
const proYearlyFallback = '44,99 €';
