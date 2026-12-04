<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Reset Password KruHub</title>
    <style>
        body { margin: 0; background: #0f0f10; color: #fff; font: 16px Arial, sans-serif; }
        main { box-sizing: border-box; max-width: 440px; margin: 12vh auto; padding: 28px; background: #1c1c1e; border-radius: 18px; }
        h1 { margin-top: 0; font-size: 24px; }
        p { color: #aaa; line-height: 1.5; }
        label { display: block; margin: 18px 0 7px; color: #ddd; }
        input, button { box-sizing: border-box; width: 100%; padding: 13px; border: 0; border-radius: 10px; font-size: 16px; }
        input { background: #2c2c2e; color: #fff; }
        button { margin-top: 22px; background: #fff; color: #111; font-weight: bold; cursor: pointer; }
        #status { min-height: 24px; color: #ff9a76; }
    </style>
</head>
<body>
<main>
    <h1>Reset password</h1>
    <p>Buat password baru untuk akun KruHub Anda.</p>
    <form id="reset-form">
        <input type="hidden" name="token" value="{{ $token }}">
        <label for="email">Email</label>
        <input id="email" name="email" type="email" value="{{ $email }}" required>
        <label for="password">Password baru</label>
        <input id="password" name="password" type="password" minlength="6" required>
        <label for="password_confirmation">Konfirmasi password</label>
        <input id="password_confirmation" name="password_confirmation" type="password" minlength="6" required>
        <button type="submit">Simpan password baru</button>
    </form>
    <p id="status" role="status"></p>
</main>
<script>
    document.getElementById('reset-form').addEventListener('submit', async (event) => {
        event.preventDefault();
        const form = new FormData(event.currentTarget);
        const response = await fetch('{{ url('/api/reset-password') }}', {
            method: 'POST',
            headers: { 'Accept': 'application/json', 'Content-Type': 'application/json' },
            body: JSON.stringify(Object.fromEntries(form.entries()))
        });
        const result = await response.json();
        document.getElementById('status').textContent = result.message || 'Permintaan gagal.';
        if (response.ok) event.currentTarget.reset();
    });
</script>
</body>
</html>
