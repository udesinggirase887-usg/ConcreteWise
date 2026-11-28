# Validate the eight concrete mix inputs without silently changing them.
concrete_predictors <- c("Cement","BlastFurnaceSlag","FlyAsh","Water",
 "Superplasticizer","CoarseAggregate","FineAggregate","Age")
concrete_labels <- c(Cement="Cement", BlastFurnaceSlag="Blast furnace slag",
 FlyAsh="Fly ash", Water="Water", Superplasticizer="Superplasticizer",
 CoarseAggregate="Coarse aggregate", FineAggregate="Fine aggregate", Age="Age")

validate_mix_inputs <- function(x, domain = NULL) {
  if (is.null(names(x)) || !all(concrete_predictors %in% names(x)))
    stop("All eight named mix inputs are required.", call. = FALSE)
  x <- x[concrete_predictors]
  vals <- suppressWarnings(as.numeric(unlist(x, use.names = FALSE)))
  names(vals) <- concrete_predictors
  if (length(vals) != 8L || any(!is.finite(vals)))
    stop("Enter a valid number for every ingredient and age.", call. = FALSE)
  if (any(vals < 0)) stop("Negative quantities are not allowed.", call. = FALSE)
  if (vals[["Age"]] <= 0 || vals[["Age"]] > 365)
    stop("Age must be greater than 0 and no more than 365 days.", call. = FALSE)
  if (all(vals[setdiff(names(vals),"Age")] == 0))
    stop("At least one cementitious ingredient and aggregate quantity must be non-zero.", call. = FALSE)
  warnings <- character()
  if (!is.null(domain)) {
    for (nm in concrete_predictors) {
      if (vals[[nm]] < domain$min[[nm]] || vals[[nm]] > domain$max[[nm]])
        warnings <- c(warnings, paste0(nm, " is outside the observed training range (",
          signif(domain$min[[nm]],4), " to ", signif(domain$max[[nm]],4), "). This is extrapolation."))
    }
  }
  list(values = vals, warnings = unique(warnings))
}

# Flag unusual multivariate combinations even when every single variable is in range.
joint_domain_warning <- function(values, joint_domain) {
  if(is.null(joint_domain)) return(character())
  point <- (as.numeric(values[concrete_predictors])-joint_domain$center)/joint_domain$scale
  distances <- sqrt(rowSums(sweep(joint_domain$training_scaled,2,point,"-")^2))
  nearest <- min(distances)
  if(nearest > joint_domain$cutoff)
    paste0("This ingredient combination is unusual relative to the training mixes ",
      "(nearest-neighbour distance ",round(nearest,2),"; reference threshold ",
      round(joint_domain$cutoff,2),"). Treat this as possible joint-domain extrapolation.")
  else character()
}
