clear all; clc; close all;

% Load the audio file
[audio_signal, Fs] = audioread('the_box.wav');

% First perform 3-bit quantization for comparison
bit_depth_3 = 3;
levels_3 = 2^bit_depth_3;

% Scale the signal between 0 and 1 (3-bit)
signal_min = min(audio_signal);
signal_max = max(audio_signal);
scaled_signal_3 = (audio_signal - signal_min) / (signal_max - signal_min);

% Perform 3-bit uniform quantization
step_size_3 = 1 / (levels_3 - 1);
quantized_signal_3 = round(scaled_signal_3/step_size_3)*step_size_3;
final_quantized_3 = quantized_signal_3 * (signal_max - signal_min) + signal_min;

% Calculate 3-bit quantization error metrics
quant_error_3 = audio_signal - final_quantized_3;
max_error_3 = max(abs(quant_error_3));
mse_3 = mean(quant_error_3.^2);
rmse_3 = sqrt(mse_3);
snr_quant_3 = 10 * log10(mean(audio_signal.^2)/mse_3);

% Now perform 5-bit quantization (original)
bit_depth = 5;
levels = 2^bit_depth;

% Scale the signal between 0 and 1 (5-bit)
scaled_signal = (audio_signal - signal_min) / (signal_max - signal_min);

% Perform 5-bit uniform quantization
step_size = 1 / (levels - 1);
quantized_signal = round(scaled_signal/step_size)*step_size;
final_quantized = quantized_signal * (signal_max - signal_min) + signal_min;

% Calculate 5-bit quantization error metrics
quant_error = audio_signal - final_quantized;
max_error = max(abs(quant_error));
mse = mean(quant_error.^2);
rmse = sqrt(mse);
snr_quant = 10 * log10(mean(audio_signal.^2)/mse);

% Display comparison of quantization error metrics
fprintf('3-bit Quantization Error Metrics:\n');
fprintf('Maximum Error: %f\n', max_error_3);
fprintf('Mean Square Error: %f\n', mse_3);
fprintf('Root Mean Square Error: %f\n', rmse_3);
fprintf('Signal-to-Quantization-Noise Ratio: %f dB\n\n', snr_quant_3);

fprintf('5-bit Quantization Error Metrics:\n');
fprintf('Maximum Error: %f\n', max_error);
fprintf('Mean Square Error: %f\n', mse);
fprintf('Root Mean Square Error: %f\n', rmse);
fprintf('Signal-to-Quantization-Noise Ratio: %f dB\n', snr_quant);

% Plot comparison of quantization errors
figure;
subplot(3,2,1);
plot(audio_signal(1:1000), 'b');
hold on;
plot(final_quantized_3(1:1000), 'r');
title('Original vs 3-bit Quantized Signal');
legend('Original', 'Quantized');
xlabel('Sample');
ylabel('Amplitude');

subplot(3,2,2);
plot(audio_signal(1:1000), 'b');
hold on;
plot(final_quantized(1:1000), 'r');
title('Original vs 5-bit Quantized Signal');
legend('Original', 'Quantized');
xlabel('Sample');
ylabel('Amplitude');

subplot(3,2,3);
plot(quant_error_3(1:1000));
title('3-bit Quantization Error');
xlabel('Sample');
ylabel('Error Amplitude');

subplot(3,2,4);
plot(quant_error(1:1000));
title('5-bit Quantization Error');
xlabel('Sample');
ylabel('Error Amplitude');

subplot(3,2,5);
histogram(quant_error_3, 50, 'Normalization', 'probability');
title('3-bit Error Distribution');
xlabel('Error Value');
ylabel('Probability');

subplot(3,2,6);
histogram(quant_error, 50, 'Normalization', 'probability');
title('5-bit Error Distribution');
xlabel('Error Value');
ylabel('Probability');

% Create binary representation matrix
% Convert quantized levels to integers (0 to 31)
level_indices = round(scaled_signal * (levels - 1));
% Initialize binary matrix
binary_matrix = zeros(length(audio_signal), bit_depth);
% Convert each sample to binary representation
for i = 1:length(audio_signal)
    binary_matrix(i,:) = de2bi(level_indices(i), bit_depth, 'left-msb');
end

% Plot original vs quantized signals (first 1000 samples for better visibility)
figure;
subplot(3,1,1);
plot(audio_signal(1:1000));
title('Original Audio Signal');
xlabel('Sample');
ylabel('Amplitude');

subplot(3,1,2);
plot(scaled_signal(1:1000));
title(['Scaled Audio Signal (' num2str(bit_depth) ' bits)']);
xlabel('Sample');
ylabel('Amplitude');

subplot(3,1,3);
plot(quantized_signal(1:1000));
title(['Quantized Audio Signal (' num2str(bit_depth) ' bits)']);
xlabel('Sample');
ylabel('Amplitude');


% Optionally save the quantized audio
audiowrite('quantized_the_box.wav', final_quantized, Fs);

% Save binary matrix for later BER analysis
save('binary_representation.mat', 'binary_matrix');

% BPSK Modulation parameters
fc = 1000;  % Carrier frequency (Hz)
Fs_mod = 44100;  % Sampling frequency (same as audio)
t = (0:length(audio_signal)-1)/Fs_mod;  % Time vector

% Initialize modulated signal matrix (one row per bit position)
bpsk_modulated = zeros(bit_depth, length(audio_signal));

% Perform BPSK modulation for each bit position
for bit_pos = 1:bit_depth
    % Get bits for current position
    bits = binary_matrix(:,bit_pos);
    
    % BPSK modulation
    % Convert 0s to -1 and keep 1s as 1 for proper phase shift
    bpsk_symbols = 2*bits - 1;
    
    % Generate modulated signal
    % Phase 0 for bit 1, phase pi for bit 0
    bpsk_modulated(bit_pos,:) = bpsk_symbols' .* cos(2*pi*fc*t);
end

% Combine all bit positions (you can also keep them separate if needed)
combined_bpsk = sum(bpsk_modulated, 1);

% Plot first 100 samples of the modulated signal
figure;
subplot(2,1,1);
plot(t(1:1000), combined_bpsk(1:1000));
title('BPSK Modulated Signal (First 100 samples)');
xlabel('Time (s)');
ylabel('Amplitude');

subplot(2,1,2);
plot(t(1:1000), bpsk_modulated(1,1:1000));
title('BPSK Modulated Signal - First Bit Position (First 100 samples)');
xlabel('Time (s)');
ylabel('Amplitude');

% Save modulated signals
save('bpsk_modulated.mat', 'bpsk_modulated', 'combined_bpsk', 'fc', 'Fs_mod'); 

% Add Gaussian Noise
SNR_dB = 20;  % Signal-to-Noise Ratio in dB (you can adjust this)
signal_power = mean(abs(combined_bpsk).^2);
noise_power = signal_power / (10^(SNR_dB/10));
noise = sqrt(noise_power) * randn(size(combined_bpsk));
noisy_signal = combined_bpsk + noise;

% Initialize matrices for demodulated signals
demodulated_bits = zeros(size(binary_matrix));

% Coherent BPSK Demodulation for each bit position
for bit_pos = 1:bit_depth
    % Get the modulated signal for this bit position
    rx_signal = bpsk_modulated(bit_pos,:) + sqrt(noise_power) * randn(size(bpsk_modulated(bit_pos,:)));
    
    % Coherent demodulation
    % Multiply by carrier and integrate over symbol period
    demod_signal = rx_signal .* cos(2*pi*fc*t);
    
    % Low pass filtering (moving average as simple filter)
    window_size = round(Fs_mod/(2*fc));  % Half period of carrier
    demod_filtered = movmean(demod_signal, window_size);
    
    % Decision threshold
    demodulated_bits(:,bit_pos) = (demod_filtered' > 0);
end

% Calculate Bit Error Rate (BER)
errors = sum(sum(demodulated_bits ~= binary_matrix));
total_bits = numel(binary_matrix);
BER = errors/total_bits;

% Plotting
figure;
subplot(3,1,1);
plot(t(1:500), combined_bpsk(1:500));
title('Original BPSK Signal');
xlabel('Time (s)');
ylabel('Amplitude');

subplot(3,1,2);
plot(t(1:500), noisy_signal(1:500));
title(['Noisy BPSK Signal (SNR = ' num2str(SNR_dB) ' dB)']);
xlabel('Time (s)');
ylabel('Amplitude');

subplot(3,1,3);
plot(t(1:500), demod_filtered(1:500));
title('Demodulated Signal (First Bit Position)');
xlabel('Time (s)');
ylabel('Amplitude');
%%
% Display BER
fprintf('Bit Error Rate: %f\n', BER);

% Save results
save('bpsk_results.mat', 'demodulated_bits', 'BER', 'SNR_dB', 'noisy_signal'); 

% Convert demodulated bits back to quantized levels
demod_level_indices = zeros(length(audio_signal), 1);
for i = 1:length(audio_signal)
    demod_level_indices(i) = bi2de(demodulated_bits(i,:), 'left-msb');
end

% Convert indices back to audio signal
demod_scaled_signal = demod_level_indices / (levels - 1);
demod_audio = demod_scaled_signal * (signal_max - signal_min) + signal_min;

% Plot original vs reconstructed audio
figure;
subplot(3,1,1);
plot(audio_signal(1:1000));
title('Original Audio Signal');
xlabel('Sample');
ylabel('Amplitude');

subplot(3,1,2);
plot(final_quantized(1:1000));
title(['Quantized Audio Signal (' num2str(bit_depth) ' bits)']);
xlabel('Sample');
ylabel('Amplitude');

subplot(3,1,3);
plot(demod_audio(1:1000));
title('Reconstructed Audio After BPSK Demodulation');
xlabel('Sample');
ylabel('Amplitude');

% Play the signals
disp('Playing Original Audio...');
sound(audio_signal, Fs);
pause(length(audio_signal)/Fs + 0.5);

disp('Playing Quantized Audio...');
sound(final_quantized, Fs);
pause(length(audio_signal)/Fs + 0.5);

disp('Playing Reconstructed Audio...');
sound(demod_audio, Fs);

% Save the reconstructed audio
audiowrite('reconstructed_audio.wav', demod_audio, Fs); 