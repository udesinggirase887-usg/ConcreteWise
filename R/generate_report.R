generate_prediction_pdf <- function(file, inputs, target, prediction, assessment, model_info) {
  grDevices::pdf(file,width=8.27,height=11.69,onefile=TRUE)
  on.exit(grDevices::dev.off(),add=TRUE)
  line <- function(label,value="",y,size=11,col="black") {
    grid::grid.text(paste0(label,value),x=.08,y=y,just="left",
      gp=grid::gpar(fontsize=size,col=col))
  }
  # Page 1: the entered mix and its prediction.
  grid::grid.newpage()
  line("ConcreteWise",size=22,y=.94,col="#183B56")
  line("Concrete strength prediction report",size=14,y=.89)
  line("Generated: ",format(Sys.time(),"%Y-%m-%d %H:%M:%S %Z"),y=.84)
  line("MIX INPUTS (kg/m3 unless stated)",y=.77,size=13,col="#183B56")
  ys <- seq(.71,.43,length.out=length(inputs))
  for(i in seq_along(inputs))
    line(paste0(names(inputs)[i],": "),format(inputs[[i]],digits=6),y=ys[i])
  line("TARGET AND PREDICTION",y=.35,size=13,col="#183B56")
  line("Required target: ",paste(target,"MPa"),y=.29)
  line("Central predicted strength: ",paste(round(prediction$prediction,2),"MPa"),y=.24)
  line("95% predictive interval: ",paste0(round(prediction$lower,2)," to ",
    round(prediction$upper,2)," MPa"),y=.19)
  line("Interval width: ",paste(round(prediction$width,2),"MPa"),y=.14)
  line("PRELIMINARY SCREENING: ",assessment$label,y=.08,size=11,col="#183B56")
  # Page 2: decision explanation, model configuration and limitations.
  grid::grid.newpage()
  line("SCREENING EXPLANATION",y=.94,size=14,col="#183B56")
  grid::grid.text(paste(strwrap(assessment$message,width=88),collapse="\n"),
    x=.08,y=.87,just="left",gp=grid::gpar(fontsize=11))
  line("MODEL INFORMATION",y=.70,size=13,col="#183B56")
  line("Model: ",model_info$model,y=.64)
  line("Trees / burn-in / retained draws: ",
    paste(model_info$ntree,model_info$nskip,model_info$ndpost,sep=" / "),y=.59)
  line("Calibration: ",model_info$calibration_method,y=.54)
  line("IMPORTANT LIMITATIONS",y=.45,size=13,col="#9B2226")
  limitation <- paste(
    "This is a research prototype using the UCI laboratory dataset. Its prediction interval is an",
    "uncertainty estimate, not a guarantee. Historical test coverage may be below 95%, particularly",
    "for stronger mixes. This report is not structural design approval, concrete acceptance, IS-code",
    "compliance, or certification. Confirm strength by appropriate laboratory testing and qualified",
    "engineering judgement. Do not use this output alone to approve a construction batch."
  )
  grid::grid.text(paste(strwrap(limitation,width=88),collapse="\n"),
    x=.08,y=.38,just="left",gp=grid::gpar(fontsize=10))
  invisible(file)
}
