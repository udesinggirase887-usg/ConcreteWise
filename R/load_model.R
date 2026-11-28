load_concrete_model <- function(path = file.path("models","bart_concrete_model.rds")) {
  if (!file.exists(path)) return(NULL)
  obj <- tryCatch(readRDS(path), error=function(e) NULL)
  required <- c("fit","domain","predictor_names","calibration_q","metadata","importance","joint_domain")
  if (is.null(obj) || !all(required %in% names(obj))) return(NULL)
  if (!identical(obj$predictor_names, concrete_predictors)) return(NULL)
  obj
}
