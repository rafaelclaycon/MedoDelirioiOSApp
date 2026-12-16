//
//  APIClient+FileDownload.swift
//  MedoDelirioBrasilia
//
//  Created by Rafael Schmitt on 27/04/23.
//

import Foundation

extension APIClient {

    /// One session for every file download, so they reuse their connections. A session per
    /// file opened a new connection each time (TCP and TLS before a single byte of audio),
    /// which was most of a first sync's download time, and never invalidated the session.
    private static let fileSession = URLSession(configuration: .default)

    static func downloadFile(from url: URL, into subfolder: String) async throws -> String {
        let documentsUrl = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        print(documentsUrl.absoluteString)
        let destinationUrl = documentsUrl.appendingPathComponent(subfolder + url.lastPathComponent)
        print(destinationUrl)
        
        if FileManager().fileExists(atPath: destinationUrl.path) {
            print("File already exists [\(destinationUrl.path)]")
            return destinationUrl.path
        } else {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            let (data, response) = try await fileSession.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                throw FileError.unableToParseResponse
            }
            guard (200...299).contains(httpResponse.statusCode) else {
                print("downloadFile() - Response: \(httpResponse.statusCode)")
                throw FileError.downloadFailed(httpResponse.statusCode)
            }
            try data.write(to: destinationUrl, options: .atomic)
            return destinationUrl.path
        }
    }
}

enum FileError: Error {
    
    case fileExists, downloadFailed(Int), unableToParseResponse
}

extension FileError: LocalizedError {
    
    public var errorDescription: String? {
        switch self {
        case .fileExists:
            return NSLocalizedString("File exists.", comment: "")
        case .downloadFailed(let errorCode):
            return NSLocalizedString("Download failed. HTTP response code: \(errorCode)", comment: "")
        case .unableToParseResponse:
            return NSLocalizedString("Unable to parse response.", comment: "")
        }
    }
}
