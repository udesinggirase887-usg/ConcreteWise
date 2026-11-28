# Validate and build a local predicted-versus-laboratory comparison record.
build_lab_validation_record <- function(prediction_record, mix_id, material_source,
                                        actual_strength, testing_age_days, notes="") {
  if(is.null(prediction_record) || is.null(prediction_record$prediction))
    stop("A completed model prediction is required.",call.=FALSE)
  mix_id <- trimws(as.character(mix_id))
  material_source <- trimws(as.character(material_source))
  if(length(mix_id)!=1L || !nzchar(mix_id))
    stop("Enter a mix or batch identifier.",call.=FALSE)
  if(length(material_source)!=1L || !nzchar(material_source))
    stop("Enter the material source.",call.=FALSE)
  if(length(actual_strength)!=1L || !is.finite(actual_strength) || actual_strength<0)
    stop("Enter a valid non-negative laboratory strength.",call.=FALSE)
  if(length(testing_age_days)!=1L || !is.finite(testing_age_days) ||
     testing_age_days<1 || testing_age_days>365)
    stop("Testing age must be between 1 and 365 days.",call.=FALSE)
  p <- prediction_record$prediction
  data.frame(
    RecordedAt=as.character(Sys.time()),MixID=mix_id,MaterialSource=material_source,
    PredictionDate=prediction_record$created,as.list(prediction_record$inputs),
    TestingAgeDays=testing_age_days,TargetMPa=prediction_record$target,
    PredictedMPa=p$prediction,Lower95MPa=p$lower,Upper95MPa=p$upper,
    ActualMPa=actual_strength,PredictionErrorMPa=actual_strength-p$prediction,
    AbsoluteErrorMPa=abs(actual_strength-p$prediction),
    ActualWithinInterval=(actual_strength>=p$lower && actual_strength<=p$upper),
    Notes=as.character(notes),check.names=FALSE
  )
}
