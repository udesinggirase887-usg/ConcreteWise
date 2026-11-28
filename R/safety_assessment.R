# Preliminary model-based screening only; never structural approval.
assess_target <- function(lower, upper, target) {
  stopifnot(length(lower)==1L, length(upper)==1L, length(target)==1L,
            is.finite(lower), is.finite(upper), is.finite(target), lower <= upper)
  if (lower >= target) {
    list(code="screen_pass", label="Preliminary screening condition met",
      message="Prediction-based screening: The lower prediction bound is above your target strength. This mix passes the model's preliminary screening criterion. Laboratory confirmation is still required.",
      colour="success")
  } else if (upper >= target) {
    list(code="borderline", label="Borderline mix",
      message="Borderline mix: The predicted range overlaps your target strength. The actual strength remains uncertain. Conduct laboratory testing before making a decision.",
      colour="warning")
  } else {
    list(code="below_target", label="Target not supported by model prediction",
      message="Target not supported by the model prediction: Even the upper prediction bound is below the required strength. Reconsider the mix design with a qualified engineer and conduct laboratory testing.",
      colour="danger")
  }
}
