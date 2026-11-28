library(shiny)
library(bslib)
library(plotly)
theme <- bs_theme(version=5, bootswatch="flatly",
  primary="#183B56", secondary="#5B7C8D", success="#2D6A4F",
  warning="#B7791F", danger="#B42318", base_font=font_google("Inter"))
ui <- navbarPage(
  title=div(tags$span("ConcreteWise",style="font-weight:700;letter-spacing:.3px"),
            tags$span("  |  Strength prediction assistant",class="small text-muted")),
  id="main_nav", theme=theme, collapsible=TRUE,
  header=tags$head(tags$link(rel="stylesheet",type="text/css",href="styles.css")),
  tabPanel("Home", value="home",
    fluidRow(column(12,
      div(class="hero",
        h1("Concrete strength, with uncertainty made clear."),
        p("A research-based BART assistant for exploring concrete mix predictions."),
        actionButton("go_calculator","Open mix calculator",class="btn btn-light btn-lg")
      ))),
    fluidRow(
      column(4, div(class="info-card",h3("01 · Enter a mix"),p("Provide eight material quantities and the concrete age."))),
      column(4, div(class="info-card",h3("02 · Review prediction"),p("See a BART estimate and its 95% predictive interval."))),
      column(4, div(class="info-card",h3("03 · Screen cautiously"),p("Compare the lower and upper bounds with your target strength.")))
    ),
    fluidRow(column(12,div(class="notice",
      strong("Research prototype — not engineering approval. "),
      "Every prediction requires laboratory confirmation. The model is not certified for structural design, batch acceptance or IS-code compliance."
    )))
  ),
  tabPanel("Mix calculator", value="calculator",
    sidebarLayout(
      sidebarPanel(width=4,
        h4("Concrete mix inputs"),
        p(class="text-muted","All ingredient quantities are in kg/m³."),
        numericInput("Cement","Cement (kg/m³)",value=NULL,min=0),
        helpText("Main binding material used in concrete."),
        numericInput("BlastFurnaceSlag","Blast furnace slag (kg/m³)",value=NULL,min=0),
        helpText("Supplementary cementitious material that can replace part of the cement."),
        numericInput("FlyAsh","Fly ash (kg/m³)",value=NULL,min=0),
        helpText("Supplementary cementitious material from coal combustion."),
        numericInput("Water","Water (kg/m³)",value=NULL,min=0),
        helpText("Water used in the concrete mix."),
        numericInput("Superplasticizer","Superplasticizer (kg/m³)",value=NULL,min=0),
        helpText("Chemical admixture used to improve workability."),
        numericInput("CoarseAggregate","Coarse aggregate (kg/m³)",value=NULL,min=0),
        helpText("Larger stone particles in the concrete."),
        numericInput("FineAggregate","Fine aggregate (kg/m³)",value=NULL,min=0),
        helpText("Fine sand-sized aggregate."),
        numericInput("Age","Concrete age (days)",value=28,min=0),
        hr(),
        h4("Required strength"),
        selectInput("target_preset","Target strength (MPa)",
          choices=c("20 MPa"="20","25 MPa"="25","30 MPa"="30","35 MPa"="35",
                    "40 MPa"="40","45 MPa"="45","50 MPa"="50","Custom"="custom"),
          selected="30"),
        conditionalPanel("input.target_preset == 'custom'",
          numericInput("target_custom","Custom target (MPa)",value=30,min=0.1,step=.1)),
        actionButton("predict_btn","Predict concrete strength",class="btn-primary btn-lg w-100"),
        br(),br(),uiOutput("model_status")
      ),
      mainPanel(width=8,
        div(class="empty-state",
          h3("Build your concrete mix"),
          p("Enter the eight quantities, choose a target strength and select Predict. Your result will open on the Prediction Results page."),
          div(class="notice",
            strong("Before you start: "),
            "Use kg/m³ for ingredients and days for age. Inputs outside the model's training domain will be flagged; they are not automatically adjusted."
          ),
          h4("What you will receive"),
          tags$ul(
            tags$li("A BART-based central strength estimate."),
            tags$li("A 95% predictive interval for a future observation."),
            tags$li("A preliminary comparison with your target strength."),
            tags$li("A downloadable PDF summary.")
          )
        )
      )
    )
  ),
  tabPanel("Prediction Results", value="results",
    h3("Concrete strength prediction"),
    uiOutput("prediction_summary"),
    plotlyOutput("interval_plot",height="280px"),
    h4("Plain-language explanation"),
    uiOutput("plain_explanation"),
    downloadButton("download_report","Download PDF report"),
    hr(),h4("Which ingredients influence the model?"),
    plotOutput("importance_plot",height="300px"),
    p(class="text-muted small","BART variable inclusion indicates predictive association, not causation.")
  ),
  tabPanel("Model explanation",
    h3("How ConcreteWise makes a prediction"),
    p("The application uses Bayesian Additive Regression Trees (BART). Instead of fitting one straight line, BART adds together many small decision trees. Each tree captures part of the relationship between the ingredients, age and strength."),
    div(class="formula-card",h4("The model in simple form"),
      p("Predicted strength = tree 1 + tree 2 + … + tree 200"))
    ,h4("What is a 95% predictive interval?"),
    p("A predictive interval describes uncertainty about the strength of a future concrete observation for a mix like the one entered. It is wider than an interval for the average modelled relationship because it also includes residual variation between observations."),
    p("For example, a hypothetical prediction of 40 MPa with a 95% predictive interval of 33–47 MPa does not guarantee that a particular batch will achieve 40 MPa or fall inside that range."),
    h4("What conformal calibration does"),
    p("A separate calibration sample is used to calculate an adjustment that expands the BART interval. The final test sample is kept separate for evaluation. Calibration aims to improve marginal coverage under exchangeability; it does not guarantee 95% coverage for every strength subgroup or every real-world supplier."),
    div(class="notice",strong("Remember: "), "A prediction interval is an uncertainty estimate, not a safety factor, code check or structural design approval.")
  ),
  tabPanel("Research and validation",
    h3("Research performance and validation"),
    p("Performance is shown only after the BART training and calibration script has completed. The final test set is not used to fit the model or choose the conformal adjustment."),
    uiOutput("validation_status"),
    tableOutput("validation_metrics"),
    h4("Coverage by predicted-strength group"),
    tableOutput("group_metrics"),
    h4("Research limitations"),
    tags$ul(
      tags$li("The training source is a historical UCI laboratory dataset, not locally produced site concrete."),
      tags$li("A nominal 95% interval may have lower observed coverage, particularly for higher predicted strengths."),
      tags$li("Split conformal calibration targets marginal coverage under exchangeability; subgroup coverage can still differ."),
      tags$li("DART and heteroscedastic BART require separate controlled experiments before being adopted as the production model."),
      tags$li("No prediction should be used alone to approve a concrete batch or structural element.")
    )
  ),
  tabPanel("Prediction history",
    h3("This session's prediction history"),
    p("History is stored locally by this app instance. Do not enter personal or confidential project information."),
    tableOutput("history_table"),
    actionButton("refresh_history","Refresh history")
  ),
  tabPanel("Lab validation", value="lab_validation",
    h3("Record a laboratory result"),
    p("Save an actual laboratory compressive-strength result alongside the most recent model prediction. These records are separate from the UCI training data and do not automatically retrain or recalibrate the model."),
    sidebarLayout(
      sidebarPanel(
        textInput("lab_mix_id","Mix / batch identifier",placeholder="e.g. MIX-2026-001"),
        textInput("lab_material_source","Material source",placeholder="Supplier / plant / source"),
        numericInput("lab_test_age","Testing age (days)",value=28,min=1,max=365),
        numericInput("lab_actual_strength","Actual laboratory strength (MPa)",value=NULL,min=0,step=.1),
        textAreaInput("lab_notes","Notes (optional)",rows=3),
        actionButton("save_lab_validation","Save lab result",class="btn-primary")
      ),
      mainPanel(
        h4("Latest prediction to be validated"),
        uiOutput("lab_linked_prediction"),
        h4("Recorded laboratory comparisons"),
        tableOutput("lab_validation_table")
      )
    )
  ),
  tabPanel("About",
    h3("About ConcreteWise"),
    p("ConcreteWise is an academic research prototype that translates Bayesian predictive modelling into an accessible concrete-strength screening workflow."),
    p("Research source: Yeh (1998), UCI Concrete Compressive Strength dataset. The training script removes exact duplicate rows and records the observed counts rather than assuming them."),
    p("The software is intended for learning and preliminary investigation. It is not certified for structural design, concrete acceptance, quality certification or compliance with Indian Standards."),
    p("Laboratory cube testing and qualified civil-engineering judgement remain essential.")
  )
)
