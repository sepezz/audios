"""Brand changes must preserve existing deployment settings and storage."""
from audios.config import AppConfig


def test_existing_install(tmp_path, monkeypatch):
    legacy = tmp_path / "hushcast.db"
    legacy.touch()
    env_file = tmp_path / ".env"
    env_file.write_text("HUSHCAST_SECURE_COOKIES=true\nAUDIOS_AUTH=disabled\n")
    monkeypatch.setenv("HUSHCAST_CONFIG_DIR", str(tmp_path))
    monkeypatch.setenv("HUSHCAST_AUTH", "enabled")
    config = AppConfig(_env_file=env_file)
    assert config.database_path == legacy
    assert config.database_url.endswith("/hushcast.db")
    assert config.secure_cookies
    assert not config.auth_disabled


def test_prefer_new_names(tmp_path, monkeypatch):
    monkeypatch.setenv("HUSHCAST_CONFIG_DIR", "old")
    monkeypatch.setenv("AUDIOS_CONFIG_DIR", str(tmp_path))
    env_file = tmp_path / ".env"
    env_file.write_text("HUSHCAST_PUBLIC_URL=https://old.example\nAUDIOS_PUBLIC_URL=https://new.example\n")
    config = AppConfig(_env_file=env_file)
    assert config.database_path == tmp_path / "audios.db"
    assert config.public_url == "https://new.example"
    assert AppConfig(config_dir=tmp_path / "custom").config_dir == tmp_path / "custom"
