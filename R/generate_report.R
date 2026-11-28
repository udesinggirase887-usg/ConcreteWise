generate_prediction_pdf <- function(file, inputs, target, prediction, assessment, model_info) {
  grDevices::pdf(file, width=8.27, height=11.69, onefile=TRUE)
  on.exit(grDevices::dev.off(), add=TRUE)
  grid::grid.newpage()
  y <- 0.94
  line <- function(label, value="", size=11, col="black") {
    grid::grid.text(paste0(label,value), x=0.08, y=y, just="left",
      gp=grid::gpar(fontsize=size, col=col))
    y <<- y - 0.045
  }
  line("ConcreteWise", size=22, col="#183B56")
  line("Concrete strength prediction report", size=14)
  line("Generated: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"))
  y <- y - 0.02
  line("MIX INPUTS (kg/m3 unless stated)", size=13, col="#183B56")
  for (nm in names(inputs)) line(paste0(nm, ": "), format(inputs[[nm]], digits=6))
  line("Age (days): ", inputs[["Age"]])
  y <- y - 0.02
  line("TARGET AND PREDICTION", size=13, col="#183B56")
  line("Required target: ", paste(target,"MPa"))
  line("Predicted strength: ", paste(round(prediction$prediction,2),"MPa"))
  line("95% predictive interval: ", paste0(round(prediction$lower,2)," to ",round(prediction$upper,2)," MPa"))
  line("Interval width: ", paste(round(prediction$width,2),"MPa"))
  y <- y - 0.02
  line("PRELIMINARY SCREENING", size=13, col="#183B56")
  line(assessment$label, size=12)
  grid::grid.text(assessment$message, x=.08, y=y, width=grid::unit(.84,"npc"),
    just="left", gp=grid::gpar(fontsize=10))
  y <- y - .12
  line("MODEL INFORMATION", size=13, col="#183B56")
  line("Model: ", model_info$model)
  line("Trees / burn-in / retained draws: ", paste(model_info$ntree,model_info$nskip,model_info$ndpost,sep=" / "))
  line("Calibration: ", model_info$calibration_method)
  y <- y - .02
  line("IMPORTANT LIMITATIONS", size=13, col="#9B2226")
  grid::grid.text(paste(
    "This is a research prototype using the UCI laboratory dataset. Its prediction interval is an",
    "uncertainty estimate, not a guarantee. Historical test coverage may be below 95%, particularly",
    "for stronger mixes. This report is not structural design approval, concrete acceptance, IS-code",
    "compliance, or certification. Confirm strength by appropriate laboratory testing and qualified",
    "engineering judgement. Do not use this output alone to approve a construction batch."
  ), x=.08, y=y, width=grid::unit(.84,"npc"), just="left",
    gp=grid::gpar(fontsize=10))
  invisible(file)
}
