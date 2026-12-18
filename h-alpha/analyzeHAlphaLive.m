%[text] # Measuring the H-alpha shift
%[text] This walkthrough extends the MATLAB Onramp stellar spectra exercise. We compare two ways to locate an absorption line: picking the lowest measured sample and fitting a parabola through that sample and its neighbors. Then we see how the choice changes the estimated radial velocity.
%%
%[text] ## 1. Build the wavelength axis
%[text] Each column in `spectra` is one spectrum. The data file gives the wavelength of the first row and the spacing between rows.
load("starData.mat", "spectra", "lambdaStart", "lambdaDelta")

[numSamples, numSpectra] = size(spectra);
wavelength = lambdaStart + (0:numSamples-1).' * lambdaDelta;  % nm
restWavelength = 656.28;  % H-alpha rest wavelength in air, nm
lightSpeed = 299792.458;  % km/s

%%
%[text] ## 2. Find the line center two ways
%[text] Search within 1.5 nm of the H-alpha rest wavelength to focus on this absorption line. For each spectrum, record the lowest sample in that window. Fit a parabola through the minimum and its two neighbors to estimate where the dip falls between samples. In these seven spectra, each minimum has a neighbor on either side within the search window.
searchHalfWidth = 1.5;  % nm
window = find(abs(wavelength - restWavelength) <= searchHalfWidth);
[~, minimumInWindow] = min(spectra(window, :), [], 1);
minimumRow = reshape(window(minimumInWindow), [], 1);
sampleCenter = wavelength(minimumRow);

fitCenter = zeros(numSpectra, 1);
fitCoefficients = zeros(numSpectra, 3);
sampleOffsets = [-1; 0; 1];

for spectrum = 1:numSpectra
    row = minimumRow(spectrum);
    intensity = spectra(row-1:row+1, spectrum);

    % Fit in units of sample spacing, with zero at the measured minimum.
    coefficients = polyfit(sampleOffsets, intensity, 2);
    vertexOffset = -coefficients(2) / (2 * coefficients(1));

    fitCenter(spectrum) = sampleCenter(spectrum) + vertexOffset * lambdaDelta;
    fitCoefficients(spectrum, :) = coefficients;
end

%%
%[text] ## 3. Compare the velocity estimates
%[text] The fractional shift is the wavelength change divided by the rest wavelength. At these speeds, multiplying by the speed of light gives the approximate radial velocity. Positive velocity means motion away from the observer.
sampleVelocity = lightSpeed * (sampleCenter - restWavelength) / restWavelength;
fitVelocity = lightSpeed * (fitCenter - restWavelength) / restWavelength;
velocityChange = fitVelocity - sampleVelocity;

results = table((1:numSpectra).', sampleCenter, fitCenter, sampleVelocity, ...
    fitVelocity, velocityChange, 'VariableNames', ...
    {'Spectrum', 'SampleCenter_nm', 'FitCenter_nm', 'SampleVelocity_km_s', ...
    'FitVelocity_km_s', 'FitMinusSample_km_s'});
disp(results)

[maxChange, example] = max(abs(velocityChange));
fprintf("Largest change: %.1f km/s (spectrum %d).\n", maxChange, example);

%%
%[text] ## 4. Visualize the difference
%[text] The left plot compares both estimates for every spectrum. The right plot zooms in on the spectrum with the largest change and shows the three samples used in its fit.
tiledlayout(1, 2, "TileSpacing", "compact")

nexttile
plot(1:numSpectra, sampleVelocity, "o", "DisplayName", "Sample minimum")
hold on
plot(1:numSpectra, fitVelocity, "x", "DisplayName", "Quadratic minimum")
yline(0, ":", "HandleVisibility", "off")
hold off
grid on
xlabel("Spectrum index")
ylabel("Estimated radial velocity (km/s)")
title("Velocity comparison")
legend("Location", "best")

nexttile
rows = minimumRow(example) + (-1:1);
curveOffsets = linspace(-1, 1, 100);
curveWavelength = sampleCenter(example) + curveOffsets * lambdaDelta;
curveIntensity = polyval(fitCoefficients(example, :), curveOffsets);

plot(wavelength(window), spectra(window, example), ".-", "DisplayName", "Local spectrum")
hold on
plot(wavelength(rows), spectra(rows, example), "o", "DisplayName", "Samples used in fit")
plot(curveWavelength, curveIntensity, "LineWidth", 2, "DisplayName", "Quadratic fit")
xline(fitCenter(example), "--", "DisplayName", "Fitted center")
xline(restWavelength, ":", "DisplayName", "Rest wavelength")
hold off
grid on
xlabel("Wavelength (nm)")
ylabel("Intensity")
title(sprintf("H-alpha in spectrum %d", example))
legend("Location", "best")
%[text] The comparison shows how sensitive the velocity estimate is to the method used to locate the dip. The fitted center is an interpolated estimate, and this exercise does not establish its measurement uncertainty.

%[appendix]{"version":"1.0"}
%---
%[metadata:view]
%   data: {"layout":"inline"}
%---
