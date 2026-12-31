/** `21.5 °C` a partir de décimas de grado. */
export function enGrados(decimas) {
  return `${(decimas / 10).toFixed(1)} °C`;
}
