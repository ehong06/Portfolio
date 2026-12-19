%[text] # P vs. PI thermostat
%[text] Does adding integral action help the room reach its setpoint? Run the same heating test with two controllers, then compare room temperature and heater command.
%[text] Use MATLAB and Simulink R2026b. Open the model folder as your MATLAB Current Folder, or select the model when prompted.
%%
%[text] ## 1. Set up the heating test
%[text] The room starts at 20 °C. After 1.5 model hours, the setpoint rises from 20 to 22 °C. Both controllers run for 24 hours with the same proportional gain, controller timing, and outdoor temperature saved in the model.
model = "pi_thermostat_comparison";
modelNameWithExtension = model + ".slx";

% Locate the model from MATLAB's Current Folder, even in the Live Editor.
modelFile = fullfile(string(pwd), modelNameWithExtension);
if ~isfile(modelFile)
    [selectedFile, selectedFolder] = uigetfile( ...
        {'pi_thermostat_comparison.slx', 'Thermostat comparison model'}, ...
        'Select pi_thermostat_comparison.slx');
    if isequal(selectedFile, 0)
        error("Select pi_thermostat_comparison.slx to continue.");
    end
    modelFile = fullfile(string(selectedFolder), string(selectedFile));
end
folder = fileparts(modelFile);
load_system(modelFile)

initialTemperature = 20;  % °C
targetTemperature = 22;   % °C
stepTime = 1.5;            % h
stopTime = 24;             % h

stepBlock = model + "/Set Temp";
set_param(stepBlock, "Time", string(stepTime), ...
    "InitialValue", string(initialTemperature), ...
    "FinalValue", string(targetTemperature), "SampleTime", "0");
set_param(model + "/House/Room/Integrator", "InitialCondition", string(initialTemperature));
set_param(model, "StopTime", string(stopTime), "MaxStep", "0.03", ...
    "SignalLogging", "on", "SignalLoggingName", "logsout", "ReturnWorkspaceOutputs", "on");

% Record the same three signals in both runs.
logSignal(stepBlock, "set_temp");
logSignal(model + "/House", "meas_temp");
logSignal(model + "/Add2", "heater_command");

%%
%[text] ## 2. Run both controllers
%[text] The first run sets the integral gain to zero, leaving proportional control alone. The second uses the PI controller's integral gain of 0.05. These overrides apply only during each run.
controller = ["P only"; "PI"];
integralGain = [0; 0.05];

for runNumber = 1:numel(controller)
    setup = Simulink.SimulationInput(model);
    setup = setVariable(setup, "Ki", integralGain(runNumber), Workspace=model);
    simulation = sim(setup);

    log = simulation.logsout;
    response(runNumber).Setpoint = loggedValues(log, "set_temp");
    response(runNumber).Temperature = loggedValues(log, "meas_temp");
    response(runNumber).Heater = loggedValues(log, "heater_command");
end

%%
%[text] ## 3. Compare tracking and heater demand
%[text] Final error is the 22 °C target minus the last room temperature. Overshoot is the amount above the target after the step, or zero if the room never goes above it. Peak heater command is measured after the step.
finalError = zeros(size(integralGain));
overshoot = zeros(size(integralGain));
peakHeaterCommand = zeros(size(integralGain));

for runNumber = 1:numel(controller)
    temperature = response(runNumber).Temperature;
    heater = response(runNumber).Heater;
    afterStep = temperature.Time >= stepTime;

    finalError(runNumber) = targetTemperature - temperature.Data(end);
    overshoot(runNumber) = max(0, max(temperature.Data(afterStep)) - targetTemperature);
    peakHeaterCommand(runNumber) = max(heater.Data(heater.Time >= stepTime));
end

metrics = table(controller, integralGain, finalError, overshoot, peakHeaterCommand, ...
    VariableNames=["Controller", "Ki", "FinalError_degC", "Overshoot_degC", "PeakHeaterCommand"])

%%
%[text] ## 4. Plot the responses
%[text] The upper panel shows room temperature tracking the setpoint. The lower panel shows the controller output before any actuator limits. The script exports both panels as one image beside the model.
fig = figure("Color", "w", "Position", [100 100 900 620]);
layout = tiledlayout(fig, 2, 1, "TileSpacing", "compact", "Padding", "compact");
tempAxes = nexttile(layout);
heaterAxes = nexttile(layout);
hold(tempAxes, "on");
hold(heaterAxes, "on");

setpoint = response(1).Setpoint;
stairs(tempAxes, setpoint.Time, setpoint.Data, ":", "Color", [0.28 0.29 0.31], ...
    "LineWidth", 1.5, "DisplayName", "Setpoint");

colors = [0.17 0.33 0.58; 0.07 0.43 0.31];
styles = ["--"; "-"];
for runNumber = 1:numel(controller)
    temperature = response(runNumber).Temperature;
    heater = response(runNumber).Heater;
    plot(tempAxes, temperature.Time, temperature.Data, styles(runNumber), ...
        "Color", colors(runNumber,:), "LineWidth", 1.7, "DisplayName", controller(runNumber));
    plot(heaterAxes, heater.Time, heater.Data, styles(runNumber), ...
        "Color", colors(runNumber,:), "LineWidth", 1.7, "DisplayName", controller(runNumber));
end

title(tempAxes, "Room temperature and setpoint");
ylabel(tempAxes, "Temperature (°C)");
title(heaterAxes, "Heater command before actuator limits");
ylabel(heaterAxes, "Heater command");
xlabel(heaterAxes, "Model time (h)");
linkaxes([tempAxes heaterAxes], "x");
xlim(tempAxes, [0 stopTime]);
allTemperatures = [response(1).Temperature.Data(:); response(2).Temperature.Data(:)];
ylim(tempAxes, [min(allTemperatures)-0.12, max(targetTemperature, max(allTemperatures))+0.12]);

% Use a light background and dark labels even when MATLAB uses dark mode.
ink = [0.09 0.16 0.15];
for ax = [tempAxes heaterAxes]
    set(ax, "Color", "w", "XColor", ink, "YColor", ink, "GridColor", ink, "GridAlpha", 0.16);
    ax.Title.Color = ink;
    ax.XLabel.Color = ink;
    ax.YLabel.Color = ink;
    grid(ax, "on");
    legend(ax, "Location", "best", "Color", "w", "TextColor", ink);
end
title(layout, "P vs. PI thermostat response", "Color", ink);
exportgraphics(fig, fullfile(folder, "pi_thermostat_response.png"), ...
    "Resolution", 200, "BackgroundColor", "white");

%%
%[text] ## Signal logging helpers
function logSignal(block, name)
ports = get_param(block, "PortHandles");
lines = get_param(block, "LineHandles");
set_param(lines.Outport(1), "Name", name);
set_param(ports.Outport(1), "DataLogging", "on", "DataLoggingNameMode", "SignalName");
end

function values = loggedValues(logs, name)
signal = get(logs, name);
values = signal.Values;
end

%[appendix]{"version":"1.0"}
%---
%[metadata:view]
%   data: {"layout":"inline"}
%---
