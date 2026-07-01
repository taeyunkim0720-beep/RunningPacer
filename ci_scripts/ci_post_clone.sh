#!/bin/sh

# Xcode Cloud 는 빌드 직전에 이 스크립트를 실행한다.
# 저장소에는 project.yml(XcodeGen) 만 두고 .xcodeproj 는 커밋하지 않으므로,
# 여기서 XcodeGen 으로 RunningPacer.xcodeproj 를 생성한다.

set -e

echo "▸ XcodeGen 설치"
brew install xcodegen

echo "▸ Xcode 프로젝트 생성"
cd "$CI_PRIMARY_REPOSITORY_PATH"
xcodegen generate

echo "▸ 완료: $(ls -d RunningPacer.xcodeproj)"
